// lib/presentation/habit_trainer/habit_trainer_state.dart

import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/presentation/habit_trainer/habit_trainer_constants.dart';
import 'package:chess_prove/presentation/habit_trainer/move_evaluation_result.dart';

import 'package:chess_prove/presentation/shared/board_navigation/game_navigation_state.dart';

export 'package:chess_prove/presentation/shared/widgets/trainer_message_panel.dart'
    show MoveQuality;

// ── Phase enum ────────────────────────────────────────────────────────────────

/// The discrete phases of a single habit-trainer turn cycle.
///
/// The training session is built around two habits that fire every time it is
/// the player's turn to move:
///
/// **Habit 1 — anticipate the opponent's threat.**
/// Even though it is the player's turn, the board first lets the player drag
/// the *opponent's* pieces to guess the best enemy reply.  After the guess,
/// the session branches based on the centipawn delta:
///
/// * **Good guess** (delta ≤ [kMistakeThresholdCp]): a success banner appears
///   in slot 1 of the message panel and, after a short delay, Habit 2 begins
///   automatically in slot 2.  No button is required.
/// * **Bad guess** (delta > [kMistakeThresholdCp]): an error banner appears
///   with three action buttons — show engine arrows, retry the guess, or
///   continue to Habit 2.
///
/// **Habit 2 — avoid blunders.**
/// The board lets the player move their own pieces.  After the move, the engine
/// evaluates the position.  If the centipawn loss exceeds the blunder threshold
/// a warning message is shown with three action buttons — show engine arrows,
/// retry the move, or acknowledge and continue.  Otherwise the session advances
/// automatically.  Either way the opponent then plays its reply and the cycle
/// restarts.
///
/// Full turn cycle:
///
/// ```
///  pickingSide
///       │  chooseSide()
///       ▼
///  loadingEngine          ← engine starting; top-N opponent moves fetched
///       │
///       ▼
///  guessingOpponentMove   ← HABIT 1: board allows moving OPPONENT'S pieces
///       │  onOpponentGuess()
///       ▼
///  showingOpponentFeedback
///       │
///       ├─ good (delta ≤ threshold): auto-advance after delay
///       │        ▼
///       │   waitingForPlayerMove   ← slot 1 keeps success banner
///       │
///       └─ bad (delta > threshold): user action required
///            │  continueAfterOpponentFeedback() / retryHabit1()
///            ▼
///       waitingForPlayerMove       ← HABIT 2: board allows PLAYER'S pieces
///            │  onPlayerMove()
///            ▼
///       evaluating                 ← engine scores the position
///            │
///            ├─ loss > threshold ──▶ showingBlunderWarning
///            │                           │  continueAfterBlunderWarning()
///            │                           │  / retryHabit2()
///            │                           ▼
///            └─ loss ≤ threshold ──▶ applyingOpponentMove (automatic)
///                                        │
///                                        ▼
///                                   loadingEngine  (next cycle)
///                                   or gameOver
/// ```
enum HabitTrainerPhase {
  /// Initial screen: the user has not yet chosen a side.
  pickingSide,

  /// The engine is starting up and fetching the top-N opponent moves so the
  /// Habit-1 guess phase can begin.
  habit1Evaluating,

  /// Habit 1 active: the player drags the *opponent's* pieces to guess the
  /// best enemy reply.
  habit11GuessingOpponentMove,

  /// The Habit-1 guess has been submitted and the result is being shown.
  ///
  /// The session branches here:
  /// * [opponentFeedbackIsGood] == true  → auto-advance to [habit21WaitingForPlayerMove]
  ///   after [kHabitGoodGuessPauseMs].
  /// * [opponentFeedbackIsGood] == false → wait for user action (show arrows /
  ///   retry / continue).
  habit12ShowingOpponentFeedback,

  /// Habit 2 active: the real position is displayed and the player makes their
  /// own move.  When [opponentFeedbackIsGood] is true, slot 1 still shows the
  /// success banner from Habit 1 so both messages coexist.
  habit21WaitingForPlayerMove,

  /// The engine is evaluating the position after the player's move.
  habit2Evaluating,

  /// The player's move exceeded the blunder threshold.  Three action buttons
  /// are shown: show engine arrows, retry the move, or continue.
  habit22ShowingBlunderWarning,

  /// The player's move was within the acceptable loss threshold.
  /// Auto-advances to [applyingOpponentMove] after a short pause.
  habit23showingGoodMoveFeedback,

  /// The opponent's reply is being applied.  The board is frozen briefly.
  applyingOpponentMove,

  // The user is navigating backwards
  navigatingBackwards,

  /// The game has ended (checkmate, stalemate, or no legal moves).
  gameOver,

  /// An unexpected error occurred.
  error,
}

// ── State ─────────────────────────────────────────────────────────────────────

/// Immutable snapshot of the habit-trainer session.
///
/// Extends [GameNavigationState], the navigation model shared by every board screen.
/// [GameNavigationState.browseFen] and [GameNavigationState.moves] are exposed here under the
/// more familiar names [browseFen] and [moves] via thin getters, so the rest of
/// this feature (notifier, extensions, mapper, widgets) keeps reading
/// `state.fen` / `state.history` exactly as before this screen started
/// extending [GameNavigationState]. [GameNavigationState.focusIndex] is always kept equal to
/// `history.length` by the constructor below, so [GameNavigationState.atFocusPosition]
/// (aliased here as [atLive]) is true exactly when the board is showing the
/// most recently committed position — this screen has no fixed "problem" to
/// focus on the way blunder review does; the focus simply tracks wherever
/// the live edge of the session currently is. This screen has no
/// free-exploration branch, so it does not apply the `ExplorableBoardState`
/// mixin.
///
/// All mutation goes through [copyWith]; the notifier never modifies fields
/// in place so the Riverpod state graph stays consistent and widget rebuilds
/// are predictable.
///
/// ### Centipawn conventions
///
/// All centipawn values are expressed from the **player's perspective**
/// (positive = player is better, negative = opponent is better).
///
/// * **Habit-1 guess delta:** `score(engineTop1) − score(playerGuess)` where
///   both scores come from [habit1OpponentAnalysisResult] (opponent's
///   perspective, already negated so positive = player advantage). Always ≥ 0.
///
/// * **Habit-2 cp loss:** `evalBefore − evalAfter`, clamped to ≥ 0. A higher
///   value means the player's move was more costly.
class HabitTrainerState extends GameNavigationState {
  // ── Phase & configuration ─────────────────────────────────────────────

  /// Current phase of the training cycle.
  final HabitTrainerPhase phase;

  ///The phase before navigating backwards.
  final HabitTrainerPhase? previousPhase;

  /// Side the player has chosen to play.  Null until [chooseSide] is called.
  final Side? playerSide;

  // ── Position & history ────────────────────────────────────────────────

  /// The FEN passed when opening this screen (or the standard start
  /// position), i.e. the position *after* [initialHistory]. Used by
  /// [restart] to reset the session. Distinct from [browseFen], which
  /// advances as the session progresses.
  final String startingFenForTraining;

  /// FEN before the first move of [moves]: the start of the source game+
  /// when the session carries a history, otherwise [startingFenForTraining].
  /// Null (standard position) if the first move has no stored FEN.
  @override
  String? get initialFen => initialHistory.isEmpty
      ? startingFenForTraining
      : initialHistory.first.fenBefore;

  /// The move history the session started with, e.g. when launched from
  /// "play from here" on an existing game rather than from scratch. Empty
  /// when the session starts at [startingFenForTraining] with no prior moves.
  /// Used by [restart] together with [startingFenForTraining] to rebuild the exact starting
  /// point.
  final List<GameMove> initialHistory;

  // ── Engine data — Habit 1 ─────────────────────────────────────────────

  /// Top-N engine variants for the opponent at the current position, used both
  /// to determine the best move and to paint proportional arrows during
  /// [showingOpponentFeedback].
  ///
  /// Null while [loadingEngine] or if analysis failed.
  final AnalysisFinalResult? habit1OpponentAnalysisResult;

  /// The FEN at the start of the current Habit-1 phase — the position where
  /// it is the *player's* turn to move.  Stored here so after the player makes
  /// his guess and fen changes, we can restore the board without replaying the full history.
  final String? habit1FenBeforeGuess;

  /// The UCI move the player dragged as their Habit-1 guess.
  final String? habit1GuessedOpponentUci;

  /// The FEN resulting from applying [habit1GuessedOpponentUci] on top of
  /// [habit1FenBeforeGuess].  Stored separately so that history browsing can
  /// restore the guessed position when the user returns to the live index
  /// during [showingOpponentFeedback].
  String? get habit1FenWithGuess {
    if (habit1FenBeforeGuess == null || habit1GuessedOpponentUci == null) {
      return null;
    }
    return chess_utils.fenAfterMove(
      habit1FenBeforeGuess!,
      habit1GuessedOpponentUci!,
    );
  }

  /// True if [habit1GuessedOpponentUci] matches [habit1OpponentAnalysisResult.topUci].
  /// Null before any guess has been made.
  bool get habit1OpponentGuessCorrect =>
      habit1OpponentAnalysisResult?.topUci == habit1GuessedOpponentUci;

  /// Move evaluation, stored separately because the guess may not be one of
  /// the moves already present in [habit1OpponentAnalysisResult].
  final MoveEvaluationResult? habit1OpponentGuessEvaluationResult;

  // ── Engine data — Habit 2 ─────────────────────────────────────────────

  /// Top variants before the player moved.
  final AnalysisFinalResult? habit2PreMoveAnalysisResult;

  /// Centipawn evaluation of the position *before* the player's move
  /// (player's perspective).  Pre-fetched during [showingOpponentFeedback]
  /// so it is ready the moment the player moves.
  int? get habit2EvalBefore => habit2PreMoveAnalysisResult?.posCentipawns;

  /// Move evaluation for the player's Habit-2 move, stored separately
  /// because the move may not be one already present in
  /// [habit2PreMoveAnalysisResult].
  final MoveEvaluationResult? habit2PlayedMoveEvaluationResult;

  /// The FEN at the start of the current Habit-2 phase — the position where
  /// it is the *player's* turn to move.  Stored here so after the player
  /// makes their move and fen changes, we can restore the board in case of
  /// retrying without replaying the full history.
  final String? habit2FenBeforeMove;

  /// The UCI move the player made during Habit 2.
  final String? habit2PlayedMoveUci;

  // ── Error ─────────────────────────────────────────────────────────────

  /// Human-readable error message shown in the [error] phase.
  final String? errorMessage;

  /// Engine and strength the opponent plays at, chosen on the start screen.
  /// Null until the session starts.
  final EngineLevel? opponentLevel;

  // ── Constructor ───────────────────────────────────────────────────────

  static const String _kStartFen = chess_utils.initialFen;

  /// Not `const` — [GameNavigationState.focusIndex] is derived from `history.length`
  /// below, so it cannot be a compile-time constant expression in general.
  HabitTrainerState({
    this.phase = HabitTrainerPhase.pickingSide,
    this.previousPhase,
    this.playerSide,
    this.startingFenForTraining = _kStartFen,
    this.initialHistory = const [],
    // FEN currently rendered on the board..
    ///
    /// During [habit11GuessingOpponentMove] this is the *real* game FEN; the
    /// opponent's guess move is applied on top of it and committed only when
    /// the player lifts the piece. After the guess is scored the board is
    /// restored to this same FEN.
    super.browseFen = _kStartFen,

    /// Ordered list of moves played so far. Only
    /// *committed* moves appear here (player moves + opponent replies);
    /// Habit-1 guesses are never included.
    ///
    super.game,
    super.moves = const [],
    super.browseIndex = -1,
    super.browseLastMove,
    super.focusIndex = 0,
    super.navigatorLocked,
    this.habit1OpponentAnalysisResult,
    this.habit1FenBeforeGuess,
    this.habit1GuessedOpponentUci,
    this.habit1OpponentGuessEvaluationResult,
    this.habit2PreMoveAnalysisResult,
    this.habit2PlayedMoveEvaluationResult,
    this.habit2FenBeforeMove,
    this.habit2PlayedMoveUci,
    this.errorMessage,
    this.opponentLevel,
  });

  // ── copyWith ──────────────────────────────────────────────────────────

  /// Returns a copy of this state with the specified fields replaced.
  ///
  /// The boolean `clear*` flags set groups of related nullable fields to null
  /// when true, taking priority over any non-null value supplied in the same
  /// call. This pattern avoids the need for a sentinel wrapper on every field.
  ///
  /// **Clear flag semantics:**
  /// * [clearHabit1Guess] — wipes all Habit-1 guess fields; used after the
  ///   player continues past the opponent-feedback phase or retries.
  /// * [clearHabit2PlayerMove] — wipes the Habit-2 working fields; used when
  ///   starting a fresh Habit-2 attempt.
  /// * [clearError] — wipes [errorMessage].
  @override
  HabitTrainerState copyWith({
    HabitTrainerPhase? phase,
    HabitTrainerPhase? previousPhase,
    Side? playerSide,
    String? startingFenForTraining,
    List<GameMove>? initialHistory,

    String? browseFen,
    Game? game,
    List<GameMove>? moves,
    int? browseIndex,
    int? focusIndex,
    GameMove? browseLastMove,
    bool clearBrowseLastMove = false,
    AnalysisFinalResult? habit1OpponentAnalysisResult,
    String? habit1FenBeforeGuess,
    String? habit1GuessedOpponentUci,
    MoveEvaluationResult? habit1OpponentGuessEvaluationResult,
    AnalysisFinalResult? habit2PreMoveAnalysisResult,
    MoveEvaluationResult? habit2PlayedMoveEvaluationResult,
    String? habit2FenBeforeMove,
    String? habit2PlayedMoveUci,
    String? errorMessage,
    EngineLevel? opponentLevel,
    bool? navigatorLocked,
    bool clearHabit1Guess = false,
    bool clearHabit2PlayerMove = false,
    bool clearError = false,
  }) {
    return HabitTrainerState(
      phase: phase ?? this.phase,
      previousPhase: previousPhase ?? this.previousPhase,
      playerSide: playerSide ?? this.playerSide,
      startingFenForTraining:
          startingFenForTraining ?? this.startingFenForTraining,
      initialHistory: initialHistory ?? this.initialHistory,
      browseFen: browseFen ?? this.browseFen,
      game: game ?? this.game,
      moves: moves ?? this.moves,
      browseIndex: browseIndex ?? this.browseIndex,
      focusIndex: focusIndex ?? this.focusIndex,
      navigatorLocked: navigatorLocked ?? this.navigatorLocked,
      browseLastMove: clearBrowseLastMove
          ? null
          : (browseLastMove ?? this.browseLastMove),
      opponentLevel: opponentLevel ?? this.opponentLevel,
      habit1OpponentAnalysisResult:
          habit1OpponentAnalysisResult ?? this.habit1OpponentAnalysisResult,
      habit1FenBeforeGuess: clearHabit1Guess
          ? null
          : (habit1FenBeforeGuess ?? this.habit1FenBeforeGuess),
      habit1GuessedOpponentUci: clearHabit1Guess
          ? null
          : (habit1GuessedOpponentUci ?? this.habit1GuessedOpponentUci),
      habit1OpponentGuessEvaluationResult: clearHabit1Guess
          ? null
          : (habit1OpponentGuessEvaluationResult ??
                this.habit1OpponentGuessEvaluationResult),
      habit2PreMoveAnalysisResult:
          habit2PreMoveAnalysisResult ?? this.habit2PreMoveAnalysisResult,
      habit2PlayedMoveEvaluationResult: clearHabit2PlayerMove
          ? null
          : (habit2PlayedMoveEvaluationResult ??
                this.habit2PlayedMoveEvaluationResult),
      habit2FenBeforeMove: clearHabit2PlayerMove
          ? null
          : (habit2FenBeforeMove ?? this.habit2FenBeforeMove),
      habit2PlayedMoveUci: clearHabit2PlayerMove
          ? null
          : (habit2PlayedMoveUci ?? this.habit2PlayedMoveUci),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  // ── Convenience getters ───────────────────────────────────────────────

  /// True when the board is displaying the most recent committed position.
  /// Alias of [atFocusPosition] — see the class-level doc for why the two
  /// coincide in this screen.
  bool get atLive => atFocusPosition;
}
