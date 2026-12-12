// lib/presentation/habit_trainer/state/habit_trainer_state_ext.dart

import 'package:dartchess/dartchess.dart' show Side;
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/presentation/habit_trainer/move_evaluation_result.dart';

import 'habit_trainer_state.dart';

/// Semantic transition methods for [HabitTrainerState].
///
/// Each method encodes one named step in the training cycle, replacing
/// raw [HabitTrainerState.copyWith] call-sites in the notifier and services
/// with self-documenting expressions such as [toGuessingOpponentMove] or
/// [toBlunderWarning].
///
/// ## Design contract
///
/// * Every method returns a **new** [HabitTrainerState] — nothing is mutated.
/// * Phase transitions that clear groups of nullable fields do so through the
///   existing `clear*` flags defined in [HabitTrainerState.copyWith], keeping
///   the single-source-of-truth for clear semantics inside the state class.
/// * Methods do **not** validate that the current phase is a legal predecessor;
///   that guard lives in the notifier / services so the extension stays pure.
extension HabitTrainerStateTransitions on HabitTrainerState {
  // ── Side picker ────────────────────────────────────────────────────────────

  /// Transitions to the engine-loading phase after the player has chosen a
  /// side and difficulty level.
  ///
  /// Clears any prior error so a previous failure banner does not persist.
  HabitTrainerState toLoadingEngine({
    required Game game,
    required Side playerSide,
    required EngineLevel opponentLevel,
  }) => copyWith(
    phase: HabitTrainerPhase.habit1Evaluating,
    game: game,
    playerSide: playerSide,
    opponentLevel: opponentLevel,
    navigatorLocked: true,
    clearError: true,
  );

  // ── Habit 1 ────────────────────────────────────────────────────────────────

  /// Transitions to [HabitTrainerPhase.habit11GuessingOpponentMove] after the engine
  /// has computed the top-N opponent variants.
  ///
  /// Records [browseFen] as [fenBeforeHabit1] so that retry and continue can both
  /// restore the real board position without replaying the full history.
  /// Clears any stale Habit-1 guess from a previous cycle.
  HabitTrainerState toGuessingOpponentMove() => copyWith(
    phase: HabitTrainerPhase.habit11GuessingOpponentMove,
    clearError: true,
    clearHabit1Guess: true,
    navigatorLocked: false,
  );

  /// Transitions to [HabitTrainerPhase.habit1Evaluating] while the delta for an
  /// out-of-top-N guess is being computed by the engine.
  ///
  /// The board is frozen during this window so the player cannot submit a
  /// second guess before the first one is scored.
  /// We must store the previous fen to be able to restore the board after showing guess feedback
  HabitTrainerState toComputingGuessDelta({
    required String fenWithGuess,
    required GameMove guessedMove,
  }) => copyWith(
    phase: HabitTrainerPhase.habit1Evaluating,
    browseFen: fenWithGuess,
    habit1FenBeforeGuess: browseFen,
    habit1GuessedOpponentUci: guessedMove.uci,
    navigatorLocked: true,
    browseLastMove: guessedMove,
  );

  /// Transitions to [HabitTrainerPhase.habit12ShowingOpponentFeedback] after the
  /// Habit-1 delta has been resolved.

  HabitTrainerState toShowingOpponentFeedback({
    required MoveEvaluationResult guessEvaluationResult,
  }) => copyWith(
    phase: HabitTrainerPhase.habit12ShowingOpponentFeedback,
    habit1OpponentGuessEvaluationResult: guessEvaluationResult,
    navigatorLocked: true,
  );

  /// Transitions back to [HabitTrainerPhase.habit11GuessingOpponentMove] for a
  /// Habit-1 retry.
  ///
  /// The real board position is restored to [fenBeforeHabit1] and the guess
  /// fields are cleared, but [habit1OpponentTopVariants] is kept so the engine does
  /// not need to re-analyze.
  HabitTrainerState toRetryHabit1() {
    final realFen = habit1FenBeforeGuess ?? startingFenForTraining;
    return copyWith(
      phase: HabitTrainerPhase.habit11GuessingOpponentMove,
      browseFen: realFen,
      clearHabit1Guess: true,
      navigatorLocked: false,
    );
  }

  // ── Habit 2 ────────────────────────────────────────────────────────────────

  /// Transitions to [HabitTrainerPhase.habit21WaitingForPlayerMove].
  ///
  /// Restores the real board position to [fenBeforeHabit1] so the player's
  /// own pieces become interactive.  The Habit-1 guess fields are deliberately
  /// **not** cleared here: the message panel reads them to keep the prediction
  /// feedback banner visible in slot 1 while the player chooses their own move.
  ///
  /// Working Habit-2 eval fields are cleared because the upcoming engine call
  /// will populate them fresh.
  HabitTrainerState toWaitingForPlayerMove() {
    final realFen = habit1FenBeforeGuess ?? startingFenForTraining;
    return copyWith(
      phase: HabitTrainerPhase.habit21WaitingForPlayerMove,
      browseFen: realFen,
      habit2PreMoveAnalysisResult: null,
      clearHabit2PlayerMove: true,
      navigatorLocked: false,
    );
  }

  /// Stores the engine pre-move analysis result (baseline eval + proportional
  /// arrow variants) once [_fetchEvalBefore] completes.
  ///
  /// The state remains in [HabitTrainerPhase.habit21WaitingForPlayerMove]; only the
  /// eval-before data is updated.
  HabitTrainerState withHabit2EvalBefore({
    required AnalysisFinalResult preMoveAnalysisResult,
  }) => copyWith(habit2PreMoveAnalysisResult: preMoveAnalysisResult);

  HabitTrainerState withHabit1GuessEval({
    required AnalysisFinalResult analysisResult,
  }) => copyWith(habit1OpponentAnalysisResult: analysisResult);

  /// Called on a state where the move is already applied (`browseFen`/`moves`
  /// already reflect it), so [fenBeforeMove] must be supplied by the caller
  /// rather than read off `this`. It is snapshotted into [habit2FenBeforeMove]
  /// so [toRetryHabit2] can roll the board back without replaying history.
  HabitTrainerState toHabit2Evaluating({
    required GameMove newGameMove,
    required String fenBeforeMove,
  }) => copyWith(
    phase: HabitTrainerPhase.habit2Evaluating,
    habit2PlayedMoveUci: newGameMove.uci,
    habit2FenBeforeMove: fenBeforeMove,
    navigatorLocked: true,
    focusIndex: browseIndex + 1,
    browseLastMove: newGameMove,
  );

  /// Transitions to [HabitTrainerPhase.habit22ShowingBlunderWarning].
  ///
  /// Captures [evalAfter] so the blunder-warning UI can always
  /// compute and display the exact centipawn loss
  HabitTrainerState toBlunderWarning({
    required MoveEvaluationResult? evaluationResult,
  }) => copyWith(
    phase: HabitTrainerPhase.habit22ShowingBlunderWarning,
    habit2PlayedMoveEvaluationResult: evaluationResult,
    clearError: true,
    navigatorLocked: true,
  );

  /// Transitions to [HabitTrainerPhase.habit23showingGoodMoveFeedback].
  ///
  /// Analogous to [toBlunderWarning] but for moves within the acceptable loss
  /// threshold.  Snapshots are still captured so the feedback banner can show
  /// the exact centipawn delta even after working fields are cleared.
  HabitTrainerState toGoodMoveFeedback({
    required MoveEvaluationResult? evaluationResult,
  }) => copyWith(
    phase: HabitTrainerPhase.habit23showingGoodMoveFeedback,
    habit2PlayedMoveEvaluationResult: evaluationResult,
    clearError: true,
    navigatorLocked: true,
  );

  /// Transitions back to [HabitTrainerPhase.habit21WaitingForPlayerMove] for a
  /// Habit-2 retry.
  ///
  /// Rolls the board back to [habit2FenBeforePlayerMove], removes the last history
  /// entry (the blundered move), and resets all per-move eval data including
  /// the snapshots so the blunder banner disappears.
  HabitTrainerState toRetryHabit2() {
    if (habit2FenBeforeMove == null) return this;

    final newHistory = moves.isEmpty
        ? <GameMove>[]
        : moves.sublist(0, moves.length - 1);

    return copyWith(
      phase: HabitTrainerPhase.habit21WaitingForPlayerMove,
      browseFen: habit2FenBeforeMove,
      moves: newHistory,
      browseIndex: newHistory.isEmpty ? -1 : newHistory.length - 1,
      focusIndex: newHistory.length,
      clearHabit2PlayerMove: true,
      navigatorLocked: false,
    );
  }

  // ── Opponent reply ─────────────────────────────────────────────────────────

  /// Transitions to [HabitTrainerPhase.applyingOpponentMove].
  ///
  /// The board is frozen while the opponent's Maia reply is being applied.
  HabitTrainerState toApplyingOpponentMove() => copyWith(
    phase: HabitTrainerPhase.applyingOpponentMove,
    navigatorLocked: true,
  );

  /// Commits the opponent's reply and starts the next Habit-1 cycle.
  ///
  /// Resets all per-cycle fields (Habit-1 guess, Habit-2 evals, engine data)
  /// so the new cycle begins with a clean slate.  Records the new position
  /// and history, then enters [HabitTrainerPhase.habit1Evaluating] while the
  /// engine fetches the top-N opponent variants for the next turn.
  HabitTrainerState toNextCycle({
    required String newFen,
    required List<GameMove> newHistory,
  }) => copyWith(
    phase: HabitTrainerPhase.habit1Evaluating,
    browseFen: newFen,
    moves: newHistory,
    browseIndex: newHistory.length - 1,
    focusIndex: newHistory.length,
    clearHabit1Guess: true,
    habit1OpponentAnalysisResult: null,
    navigatorLocked: true,
  );

  HabitTrainerState toNavigateBackwards(HabitTrainerPhase previousPhase) =>
      copyWith(
        phase: HabitTrainerPhase.navigatingBackwards,
        previousPhase: previousPhase,
      );

  HabitTrainerState fromNavigateBackwards() => copyWith(phase: previousPhase);

  /// Commits the opponent's reply and skips directly to Habit 2.
  ///
  /// Used when the opponent's move delivers check to the player: in that
  /// position there are no legal moves for the opponent to guess (Habit 1
  /// would be meaningless), so the cycle jumps straight to
  /// [HabitTrainerPhase.habit21WaitingForPlayerMove].
  ///
  /// Sets [fenBeforeHabit1] to [newFen] so that the "restore to real
  /// position" logic in [toWaitingForPlayerMove] targets the correct square.
  HabitTrainerState toSkipHabit1({
    required String newFen,
    required List<GameMove> newHistory,
  }) => copyWith(
    phase: HabitTrainerPhase.habit21WaitingForPlayerMove,
    browseFen: newFen,
    moves: newHistory,
    browseIndex: newHistory.length - 1,
    focusIndex: newHistory.length,
    clearHabit2PlayerMove: true,
    habit2PreMoveAnalysisResult: null,
  );

  // ── Terminal states ────────────────────────────────────────────────────────

  /// Transitions to [HabitTrainerPhase.gameOver] with the final board position
  /// and history visible in the move navigator.
  HabitTrainerState toGameOver({
    required String finalFen,
    required List<GameMove> finalHistory,
  }) => copyWith(
    phase: HabitTrainerPhase.gameOver,
    browseFen: finalFen,
    moves: finalHistory,
    browseIndex: finalHistory.length - 1,
    focusIndex: finalHistory.length,
    navigatorLocked: false,
  );

  /// Transitions to [HabitTrainerPhase.error] with a human-readable message.
  HabitTrainerState toError(String message) =>
      copyWith(phase: HabitTrainerPhase.error, errorMessage: message);

  // ── History browsing ───────────────────────────────────────────────────────

  /// Updates [browseIndex] and [browseFen] for history navigation.
  ///
  /// [newFen] is pre-computed by the notifier (either replayed from history
  /// or taken from [habit1FenWithGuess] for the live index during
  /// [showingOpponentFeedback]) so this method stays pure and stateless.
  HabitTrainerState toBrowseIndex({
    required int index,
    required String newFen,
  }) => copyWith(browseIndex: index, browseFen: newFen);
}
