// lib/presentation/habit_trainer/notifier/habit_trainer_notifier.dart

import 'dart:async';

import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart'
    show AnalysisFinalResult;
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/presentation/habit_trainer/services/habit_engine_service.dart';
import 'package:chess_prove/presentation/shared/board/board_widget_params.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_with_navigator_controller.dart';
import 'package:chess_prove/presentation/shared/board_navigation/navigation_logic.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/engine/engine_repository_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'habit_trainer_constants.dart';
import 'opponent_move_outcome.dart';
import 'habit_trainer_state.dart';
import 'habit_trainer_state_ext.dart';

part 'habit_trainer_notifier.g.dart';

// ── Notifier ──────────────────────────────────────────────────────────────────

/// State notifier for the habit-trainer feature.
///
/// ## Role
///
/// This notifier is a **thin orchestrator**: it owns [HabitTrainerState] and
/// decides *when* each phase transition happens, but delegates every engine
/// call to [HabitEngineService] and the chess logic of the opponent's move to
/// [applyOpponentMove].
///
/// ## Training cycle overview
///
/// ```
/// startTraining()
///   └─ [opponent must move first?]
///        ├─ yes → _applyOpponentMove() → outcome
///        └─ no  → _habit1Enter()
///
/// _habit1Enter()                                 ← Habit 1
///   └─ analyzeOpponentReplies() → state = withHabit1GuessEval(...)
///
/// habit1OnOpponentGuess(move)
///   └─ scoreMove()
///        ├─ good → _autoAdvanceToHabit2()
///        └─ bad  → wait for user action
///
/// _habit2Enter()                                 ← Habit 2
///   └─ evaluateBefore() → state = withHabit2EvalBefore(...)
///
/// habit2OnPlayerMove(move)
///   └─ scoreMove()
///        ├─ blunder → state = toBlunderWarning(...)
///        └─ good    → state = toGoodMoveFeedback(...)
///                          └─ _autoAdvanceAfterGoodMove()
///
/// _applyOpponentMove() / _resolveOpponentOutcome()
///   └─ playOpponentMove()
///        ├─ GameOverOutcome  → state = toGameOver(...)
///        ├─ CheckOutcome     → state = toSkipHabit1(...) → Habit 2
///        └─ NormalOutcome    → state = toNextCycle(...)  → Habit 1
/// ```
///
/// ## Family parameter
///
/// The provider is a Riverpod family keyed on (starting FEN, starting
/// history). Both together identify a training session: the same FEN
/// reached via different histories is a different session and must not
/// share cached state. [initialHistory] is an [IList] rather than a plain
/// [List] because family arguments need value equality — a freshly built
/// [List] with identical contents on every rebuild would otherwise be seen
/// as a new family key and silently reset the session.
@riverpod
class HabitTrainer extends _$HabitTrainer
    implements BoardWithNavigatorController {
  // Services are created lazily so they capture [ref] after the notifier is
  // fully initialized.  They are stored as fields to avoid repeated
  // construction on every async call.
  late final HabitEngineService _engine = HabitEngineService(ref);

  /// Analysis of the opponent's replies for the current Habit-1 cycle.
  Future<AnalysisFinalResult>? _habit1Analysis;

  /// Evaluation of the position before the player's move in Habit 2; null
  /// when the engine failed.
  Future<AnalysisFinalResult?>? _habit2Baseline;

  int _activeEngineTasks = 0;
  EngineType? _opponentEngineType;

  Future<T> _runEngineTask<T>(Future<T> Function() action) async {
    _activeEngineTasks++;
    try {
      return await action();
    } finally {
      _activeEngineTasks--;
    }
  }

  @override
  HabitTrainerState build(String initialFen, IList<GameMove> initialHistory) {
    ref.onDispose(() {
      if (_activeEngineTasks > 0) {
        unawaited(
          ref
              .read(engineRepositoryProvider(EngineType.stockfish))
              .stop()
              .catchError((Object _) {}),
        );
        final opponentEngine = _opponentEngineType;
        if (opponentEngine != null && opponentEngine != EngineType.stockfish) {
          unawaited(
            ref
                .read(engineRepositoryProvider(opponentEngine))
                .stop()
                .catchError((Object _) {}),
          );
        }
      }
    });

    final history = initialHistory.unlock;
    return HabitTrainerState(
      startingFenForTraining: initialFen,
      initialHistory: history,
      browseFen: initialFen,
      moves: history,
      browseIndex: history.length - 1,
      focusIndex: history.length,
    );
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Called when the player confirms their choice on [HabitTrainerStartView]
  /// by tapping "Start".
  ///
  /// Saves the chosen side and opponent level, starts the engines, then
  /// branches:
  ///
  /// * **Player moves first** — enters Habit 1 immediately.
  /// * **Opponent moves first** — plays the opponent's opening move, then
  ///   enters the standard Habit-1 cycle.
  Future<void> startTraining(Side side, EngineLevel level) async {
    _opponentEngineType = level.engine;
    state = state.toLoadingEngine(
      game: Game.synthetic(userIsWhite: side == Side.white),
      playerSide: side,
      opponentLevel: level,
    );

    try {
      await _engine.prepare(level);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.toError('Error starting the engines: $e');
      return;
    }

    // Determine whether the opponent must play before the habit loop begins.
    final startPos = Chess.fromSetup(Setup.parseFen(state.browseFen));
    final opponentMovesFirst =
        (side == Side.black && startPos.turn == Side.white) ||
        (side == Side.white && startPos.turn == Side.black);

    if (opponentMovesFirst) {
      await _applyOpponentMove();
    } else {
      await _habit1Enter();
    }
  }

  /// Called by the board's `onMove` callback during
  /// [HabitTrainerPhase.habit11GuessingOpponentMove].
  ///
  /// Scores the player's Habit-1 guess against the engine's top choice and
  /// transitions to [showingOpponentFeedback].  If the guess is within the
  /// acceptable threshold the board advances to Habit 2 automatically after
  /// a short pause; otherwise the player must choose an action.
  Future<void> habit1OnOpponentGuess(NormalMove move) async {
    if (state.phase != HabitTrainerPhase.habit11GuessingOpponentMove) return;

    final uci = chess_utils.moveToUci(move);
    final fenWithGuess = chess_utils.fenAfterMove(
      chess_utils.flipTurnInFen(state.browseFen),
      uci,
    );
    if (fenWithGuess == null) {
      state = state.toError('Error making the prediction');
      return;
    }
    final gameMove = NavigationLogic.getGameMoveOfNextMoveFlippingTurn(
      state,
      move,
    );
    if (gameMove == null) {
      return;
    }

    // Show a brief loading indicator while the delta is computed.
    // For guesses already in the top-N this resolves almost instantly.
    state = state.toComputingGuessDelta(
      fenWithGuess: fenWithGuess,
      guessedMove: gameMove,
    );

    // The player may move before the analysis of this cycle has finished.
    final AnalysisFinalResult analysis;
    try {
      final analysisFuture = _habit1Analysis ??= _runEngineTask(
        () => _engine.analyzeOpponentReplies(
          state.habit1FenBeforeGuess ?? state.browseFen,
        ),
      );
      analysis = await analysisFuture;
    } catch (_) {
      if (ref.mounted && state.phase != HabitTrainerPhase.error) {
        state = state.toError('Error analyzing the position');
      }
      return;
    }
    if (!ref.mounted) return;

    final result = await _runEngineTask(
      () => _engine.scoreMove(uci: uci, analysis: analysis),
    );
    if (!ref.mounted) return;

    // Apply the guessed move visually so the player sees where the piece lands.
    state = state.toShowingOpponentFeedback(guessEvaluationResult: result);

    if (!result.isBlunder) {
      await _autoAdvanceToHabit2();
    }
  }

  /// Called when the player taps "Continue" after a bad Habit-1 guess.
  Future<void> habit1ContinueAfterOpponentFeedback() async {
    if (state.phase != HabitTrainerPhase.habit12ShowingOpponentFeedback) return;
    await _habit2Enter();
  }

  /// Called when the player taps "Try again" after a bad Habit-1 guess.
  ///
  /// Restores the real board position and clears the guess fields, but keeps
  /// [opponentTopVariants] so the engine does not need to re-analyze.
  void habit1Retry() {
    if (state.phase != HabitTrainerPhase.habit12ShowingOpponentFeedback) return;
    state = state.toRetryHabit1();
  }

  /// Called by the board's `onMove` callback during
  /// [HabitTrainerPhase.habit21WaitingForPlayerMove].
  ///
  /// [move] is always fully resolved — chessground resolves promotion
  /// internally and only calls back once a piece has been chosen, if the
  /// player's move happens to be a promotion.
  ///
  /// Commits the move to the history, evaluates it with the engine, and
  /// transitions to either [showingBlunderWarning] or [showingGoodMoveFeedback].
  Future<void> habit2OnPlayerMove(NormalMove move) async {
    if (state.phase != HabitTrainerPhase.habit21WaitingForPlayerMove) return;

    // Snapshot the position before the move is applied — 'state' still
    // holds it here, before NavigationLogic.appendMove advances browseFen.
    final fenBeforeMove = state.browseFen;
    final newState =
        NavigationLogic.appendMove(state, move) as HabitTrainerState;

    final newGameMove = newState.navigatorMoves.last;
    if (newGameMove.uci == null) {
      return;
    }

    // A move that delivers checkmate ends the session immediately: there is
    // no opponent reply to compute, and mate can never be a blunder, so the
    // usual cp-loss evaluation is skipped entirely.
    if (chess_utils.isCheckmateFen(newState.browseFen)) {
      state = newState.toGameOver(
        finalFen: newState.browseFen,
        finalHistory: newState.moves,
      );
      return;
    }
    state = newState.toHabit2Evaluating(
      newGameMove: newGameMove,
      fenBeforeMove: fenBeforeMove,
    );

    try {
      // The player may move before the baseline has been stored.
      final before = await _habit2Baseline;
      final result = await _runEngineTask(
        () => _engine.scoreMove(uci: newGameMove.uci!, analysis: before),
      );
      if (!ref.mounted) return;

      if (result.isBlunder) {
        state = state.toBlunderWarning(evaluationResult: result);
      } else {
        state = state.toGoodMoveFeedback(evaluationResult: result);

        // Start computing the opponent's reply in parallel with the feedback
        // pause so the animation feels instant when the pause ends.
        final opponentFuture = _runEngineTask(
          () => _engine.playOpponentMove(
            fen: state.browseFen,
            history: state.moves,
            level: state.opponentLevel!,
          ),
        );
        _autoAdvanceAfterGoodMove(opponentFuture);
      }
    } catch (e) {
      if (!ref.mounted) return;
      state = state.toError('Error evaluating the move: $e');
    }
  }

  /// Called when the player taps "Continue" after a blunder warning.
  Future<void> habit2ContinueAfterBlunderWarning() async {
    if (state.phase != HabitTrainerPhase.habit22ShowingBlunderWarning) return;
    await _applyOpponentMove();
  }

  /// Called when the player taps "Try again" after a blunder warning.
  ///
  /// Rolls the board back to [fenBeforePlayerMove] and re-fetches [evalBefore]
  /// so the baseline is accurate for the retried move.
  void habit2Retry() {
    if (state.phase != HabitTrainerPhase.habit22ShowingBlunderWarning) return;

    if (state.habit2FenBeforeMove == null) return;

    state = state.toRetryHabit2();
    //await _fetchAndStoreEvalBefore(fenToRestore);
  }

  /// Navigate to a specific position in the move history.
  ///
  /// [index] of -1 shows the initial position; [history.length - 1] shows the
  /// most recent move.  Navigation is only allowed during phases where the
  /// board is frozen (feedback, blunder warning, game over).
  ///
  /// During [showingOpponentFeedback] the live index shows the position
  /// resulting from the Habit-1 guess rather than the last committed move.
  @override
  void goTo(int index) {
    //if (!allowedPhases.contains(state.phase)) return;
    final oldBrowseIndex = state.browseIndex;
    final lastIndex = state.navigatorMoves.length - 1;

    final newState = NavigationLogic.goTo(state, index) as HabitTrainerState;
    if (state.phase == HabitTrainerPhase.navigatingBackwards &&
        oldBrowseIndex != lastIndex &&
        newState.browseIndex == lastIndex) {
      //back to live game
      final restored = newState.fromNavigateBackwards();
      state = restored;
      if (restored.phase == HabitTrainerPhase.habit11GuessingOpponentMove &&
          restored.habit1OpponentAnalysisResult == null) {
        unawaited(_habit1Enter());
      } else if (restored.phase ==
              HabitTrainerPhase.habit21WaitingForPlayerMove &&
          restored.habit2PreMoveAnalysisResult == null) {
        unawaited(_fetchAndStoreEvalBefore(restored.browseFen));
      } else if (restored.phase ==
              HabitTrainerPhase.habit12ShowingOpponentFeedback &&
          restored.habit1OpponentGuessCorrect) {
        unawaited(_habit2Enter());
      }
      return;
    }
    if (state.phase != HabitTrainerPhase.navigatingBackwards &&
        oldBrowseIndex == lastIndex &&
        newState.browseIndex < lastIndex) {
      state = newState.toNavigateBackwards(state.phase);
      return;
    }
    state = newState;
  }

  /// Resets the session to its initial state for the same starting FEN.
  /// and the same starting history — both fields survive every phase
  /// transition through [HabitTrainerState.copyWith].
  void restart() {
    _habit1Analysis = null;
    _habit2Baseline = null;
    state = HabitTrainerState(
      startingFenForTraining: state.startingFenForTraining,
      initialHistory: state.initialHistory,
      browseFen: state.startingFenForTraining,
      moves: state.initialHistory,
      browseIndex: state.initialHistory.length - 1,
      focusIndex: state.initialHistory.length,
    );
  }

  /// Fetches the top-N opponent variants and transitions to
  /// [HabitTrainerPhase.habit11GuessingOpponentMove] to begin a new Habit-1 cycle.
  Future<void> _habit1Enter() async {
    try {
      state = state.toGuessingOpponentMove();

      final analysis = _runEngineTask(
        () => _engine.analyzeOpponentReplies(state.browseFen),
      );
      _habit1Analysis = analysis;
      final result = await analysis;
      if (!ref.mounted) return;
      state = state.withHabit1GuessEval(analysisResult: result);
    } catch (e) {
      if (!ref.mounted) return;
      if (state.phase == HabitTrainerPhase.navigatingBackwards ||
          ref.read(engineEnabledProvider)) {
        _habit1Analysis = null;
        return;
      }
      state = state.toError('Error analyzing the position: $e');
    }
  }

  /// Transitions to Habit 2: restores the real board position and pre-fetches
  /// the baseline centipawn evaluation.
  Future<void> _habit2Enter() async {
    state = state.toWaitingForPlayerMove();
    await _fetchAndStoreEvalBefore(state.browseFen);
  }

  /// Schedules an automatic transition from [showingOpponentFeedback] to
  /// [waitingForPlayerMove] after [kHabitGoodGuessPauseMs] milliseconds.
  ///
  /// The pause lets the player read the success banner before the board
  /// unlocks for Habit 2.  The guard on the current phase prevents double
  /// transitions if the user taps restart during the delay.
  Future<void> _autoAdvanceToHabit2() async {
    await Future.delayed(const Duration(milliseconds: kHabitGoodGuessPauseMs));

    if (state.phase != HabitTrainerPhase.habit12ShowingOpponentFeedback) return;
    await _habit2Enter();
  }

  /// Applies the opponent's move
  /// after [habit2ContinueAfterBlunderWarning].
  /// Or at the start of training
  Future<void> _applyOpponentMove() async {
    state = state.toApplyingOpponentMove();
    try {
      final outcome = await _runEngineTask(
        () => _engine.playOpponentMove(
          fen: state.browseFen,
          history: state.moves,
          level: state.opponentLevel!,
        ),
      );
      if (!ref.mounted) return;

      await _resolveOpponentOutcome(outcome);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.toError('Error calculating opponent move: $e');
    }
  }

  /// Schedules the opponent's reply to play after the good-move feedback pause.
  ///
  /// [opponentFuture] is the already-started computation of the opponent's
  /// reply, so the engine works in parallel with the
  /// [kHabitGoodMoveFeedbackPauseMs] delay. If the engine finishes before the
  /// pause, the await resolves instantly.
  Future<void> _autoAdvanceAfterGoodMove(
    Future<OpponentMoveOutcome> opponentFuture,
  ) async {
    await Future.delayed(
      const Duration(milliseconds: kHabitGoodMoveFeedbackPauseMs),
    );
    if (!ref.mounted) return;
    if (state.phase != HabitTrainerPhase.habit23showingGoodMoveFeedback) return;

    try {
      final outcome = await opponentFuture;

      state = state.toApplyingOpponentMove();
      await _resolveOpponentOutcome(outcome);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.toError('Error calculating opponent move: $e');
    }
  }

  /// Allows the player to voluntarily end the game and proceed to analysis.
  ///
  /// This method transitions the session to the [HabitTrainerPhase.gameOver]
  /// state with the current position and move history.  The UI can then offer
  /// an "Analyze" button that opens the analysis board.
  ///
  /// The method does nothing if the session is already in a terminal phase
  /// (game over or error).
  void abandonGame() {
    if (state.phase == HabitTrainerPhase.gameOver ||
        state.phase == HabitTrainerPhase.error) {
      return;
    }
    // Optionally, we could add a custom reason, e.g., "Player resigned".
    state = state.toGameOver(
      finalFen: state.browseFen,
      finalHistory: state.moves,
    );
  }

  /// Branches on [OpponentMoveOutcome] and performs the appropriate state
  /// transition plus follow-up action.
  ///
  /// This is the single place where all three outcome types are handled,
  /// eliminating the duplicated branching that previously appeared in both
  /// [_applyInitialOpponentMove] and [_applyMaiaOpponentMove].
  Future<void> _resolveOpponentOutcome(OpponentMoveOutcome outcome) async {
    switch (outcome) {
      case GameOverOutcome(:final fen, :final history):
        state = state.toGameOver(finalFen: fen, finalHistory: history);

      case CheckOutcome(fen: final newFen, history: final newHistory):
        // Skip Habit 1 — the player is in check and has no moves to guess.
        state = state.toSkipHabit1(newFen: newFen, newHistory: newHistory);
        await _fetchAndStoreEvalBefore(newFen);

      case NormalOutcome(fen: final newFen, history: final newHistory):
        state = state.toNextCycle(newFen: newFen, newHistory: newHistory);
        await _habit1Enter();
    }
  }

  /// Evaluates [fen] with the engine and stores the result in state as
  /// [withEvalBefore].
  ///
  /// Failure is non-fatal: if [fetchEvalBefore] returns null the state is not
  /// updated and the cp-loss quality will fall back to [MoveQuality.good].
  Future<void> _fetchAndStoreEvalBefore(String fen) async {
    final baseline = _runEngineTask(() => _engine.evaluateBefore(fen));
    _habit2Baseline = baseline;
    final result = await baseline;
    if (!ref.mounted) return;

    if (result != null) {
      state = state.withHabit2EvalBefore(preMoveAnalysisResult: result);
    }
  }

  @override
  BoardWidgetParams buildBoardWidgetParams() {
    final lastMove = state.navigatorMoves.isNotEmpty
        ? state.navigatorMoves.last
        : null;
    if (state.playerSide == null) {
      return BoardWidgetParams(fen: state.browseFen, interactive: false);
    }

    switch (state.phase) {
      //fake move, not in navigatorMoves
      case HabitTrainerPhase.habit1Evaluating:
        return BoardWidgetParams(
          fen: state.browseFen,
          interactive: true,
          lastMove: state.browseLastMove,
        );
      case HabitTrainerPhase.habit11GuessingOpponentMove:
        // Flip the FEN turn so ChessBoardWidget generates the opponent's
        // legal moves. The board still displays the real position visually
        // — flipping the turn field has no visual effect.
        final flippedFen = chess_utils.flipTurnInFen(state.browseFen);
        return BoardWidgetParams(
          fen: flippedFen,
          interactive: true,
          lastMove: lastMove,
        );

      case HabitTrainerPhase.habit21WaitingForPlayerMove:
        // Standard Habit-2 move: only the player's own pieces are draggable.
        return BoardWidgetParams(
          fen: state.browseFen,
          interactive: true,
          lastMove: lastMove,
        );

      default:
        return BoardWidgetParams(
          fen: state.browseFen,
          interactive: false,
          lastMove: lastMove,
        );
    }
  }

  /// Returns the `onMove` callback appropriate for the current phase, or
  /// null when the board should not accept input at all.
  ///
  /// Kept alongside [boardWidgetParams] rather than folded into it because
  /// the board widget takes `onMove` as its own parameter, separate from the
  /// position/interactivity snapshot — see `ChessBoardWidget`.
  @override
  bool onUserMove(NormalMove move) {
    switch (state.phase) {
      case HabitTrainerPhase.habit11GuessingOpponentMove:
        habit1OnOpponentGuess(move);
        return true;

      case HabitTrainerPhase.habit21WaitingForPlayerMove:
        habit2OnPlayerMove(move);
        return true;

      default:
        return false;
    }
  }
}
