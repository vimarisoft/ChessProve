// presentation/blunder_trainer/blunder_trainer_state.dart

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';

import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/game_move_annotation.dart';

part 'blunder_trainer_state.freezed.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Constants
// ─────────────────────────────────────────────────────────────────────────────

/// Number of positions fetched per batch (per type) from the database.
///
/// Each call to `getErrorMovesForTraining` and `getNonErrorMovesForTraining`
/// returns at most [kTrainerBatchSize] rows, ordered randomly by SQLite.
/// The session shows pairs (one error + one non-error) until the batch is
/// exhausted, then reloads automatically if the user continues.
///
/// Keeping this value moderate (20) ensures:
/// - The DB query is fast even on large databases.
/// - Positions within a single session are unlikely to repeat.
/// - Memory pressure from holding allMoves lists is bounded.
const int kTrainerMaxBatchSize = 20;

/// Minimum full-move number a non-error position must have to be included in
/// training. Positions from the opening phase are excluded because the user
/// would be expected to know standard theory moves, making the "is this an
/// error?" question less meaningful.
const int kMinMoveNumberForNonError = 15;

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerPhase
// ─────────────────────────────────────────────────────────────────────────────

/// Lifecycle phase of a blunder-trainer session.
///
/// [BlunderTrainerScreen] renders a different child widget for each phase:
///
/// | Phase    | Widget shown                     |
/// |----------|----------------------------------|
/// | criteria | inline criteria configuration    |
/// | training | [BlunderTrainerExerciseWidget]   |
/// | results  | [BlunderTrainerResultsWidget]    |
enum BlunderTrainerPhase {
  /// The user is choosing filter criteria before the session begins.
  criteria,

  /// An active training session is in progress.
  training,

  /// The session has ended and statistics are being shown.
  results,
}

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerPosition
// ─────────────────────────────────────────────────────────────────────────────

/// A single position to be shown during a training session.
///
/// The [isError] flag determines how the user's answer is evaluated:
///
/// - [isError] = true  → the position is annotated as a blunder or missed
///   opportunity; the correct answer is "yes, this is an error".
/// - [isError] = false → the position is a normal user move that was not
///   flagged as an error; the correct answer is "no, this is not an error".
///
/// [fen] is the board position immediately *before* [gameMove] was played,
/// so the user sees the position they were facing when they had to decide.
/// The move they actually played is visualized as a coloured arrow on the
/// board.
///
/// [allMoves] holds every move of the parent game, required by the board
/// navigator so the user can step back for context.
@freezed
abstract class BlunderTrainerPosition with _$BlunderTrainerPosition {
  const factory BlunderTrainerPosition({
    /// The move that was played at the training position.
    required GameMove gameMove,

    /// Whether this position is annotated as an error (blunder or opportunity).
    required bool isError,

    /// FEN of the board immediately before [gameMove] was played.
    required String fen,

    /// All moves of the game [gameMove] belongs to. Used by the board
    /// navigator to allow backward navigation for context.
    required List<GameMove> allMoves,

    /// Post-answer snapshot of [gameMove.gameMoveAnnotation] with
    /// `timesSeen`/`timesCorrect` incremented, so the UI can display
    /// up-to-date counters immediately after answering. Null until the
    /// position has been answered. Kept separate from [gameMove] so
    /// display-only updates never affect the board provider's family key.
    GameMoveAnnotation? liveAnnotation,
  }) = _BlunderTrainerPosition;
}

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerStats
// ─────────────────────────────────────────────────────────────────────────────

/// Accumulated statistics for the current training session.
///
/// Updated after each position is answered. Used by [BlunderTrainerResultsWidget]
/// to display a session summary.
@freezed
abstract class BlunderTrainerStats with _$BlunderTrainerStats {
  const BlunderTrainerStats._();

  const factory BlunderTrainerStats({
    /// Total number of positions shown and answered so far.
    @Default(0) int seen,

    /// Number of error positions shown.
    @Default(0) int errorsShown,

    /// Number of error positions correctly identified as errors.
    @Default(0) int errorsCorrect,

    /// Number of non-error positions shown.
    @Default(0) int nonErrorsShown,

    /// Number of non-error positions correctly identified as non-errors.
    @Default(0) int nonErrorsCorrect,
  }) = _BlunderTrainerStats;

  // ── Derived metrics ───────────────────────────────────────────────────────

  /// Percentage of error positions the user correctly identified (0–100).
  /// Returns 100 when no error positions have been shown yet.
  double get errorAccuracy =>
      errorsShown == 0 ? 100 : (errorsCorrect / errorsShown) * 100;

  /// Percentage of non-error positions the user correctly identified (0–100).
  /// Returns 100 when no non-error positions have been shown yet.
  double get nonErrorAccuracy =>
      nonErrorsShown == 0 ? 100 : (nonErrorsCorrect / nonErrorsShown) * 100;

  /// Overall accuracy across all position types (0–100).
  /// Returns 100 when no positions have been answered yet.
  double get overallAccuracy {
    final total = errorsShown + nonErrorsShown;
    if (total == 0) return 100;
    return ((errorsCorrect + nonErrorsCorrect) / total) * 100;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerState
// ─────────────────────────────────────────────────────────────────────────────

/// Full state snapshot for a blunder-trainer session.
///
/// Owned by [BlunderTrainerNotifier]. All fields are immutable; the notifier
/// produces a new state instance via [copyWith] for every transition.
///
/// ## Phase lifecycle
///
/// ```
///  criteria ──► training ──► results
///     ▲             │
///     └─────────────┘  (user restarts session)
/// ```
///
/// ## Position list management
///
/// [positions] holds the current batch of mixed positions (errors interleaved
/// with non-errors, then shuffled). [currentIndex] points to the position
/// currently shown. When [currentIndex] reaches `positions.length` the
/// notifier reloads a new batch automatically with the same criteria.
@freezed
abstract class BlunderTrainerState with _$BlunderTrainerState {
  const factory BlunderTrainerState({
    /// Current lifecycle phase of the session.
    @Default(BlunderTrainerPhase.criteria) BlunderTrainerPhase phase,

    /// Filter criteria chosen by the user. Null until the criteria sheet is
    /// confirmed for the first time.
    BlunderTrainerCriteria? criteria,

    /// Ordered list of positions for the current batch, already shuffled.
    ///
    /// Built by [BlunderTrainerNotifier._buildPositions]: errors and
    /// non-errors are balanced to a 50/50 mix, then the combined list is
    /// shuffled so the ordering is unpredictable during the session.
    @Default([]) List<BlunderTrainerPosition> positions,

    /// Index into [positions] pointing to the position currently displayed.
    @Default(0) int currentIndex,

    /// Accumulated session statistics.
    @Default(BlunderTrainerStats()) BlunderTrainerStats stats,

    /// Whether the user has already answered the current position.
    ///
    /// Controls which panel is shown in [BlunderTrainerExerciseWidget]:
    /// - false → answer buttons ("¿Es un error?")
    /// - true  → feedback panel with "Continue" / "Finish"
    @Default(false) bool isAnswered,

    /// Whether the user's last answer was correct. Null when [isAnswered]
    /// is false (position not yet answered).
    bool? lastAnswerCorrect,

    /// Whether the notifier is loading a new batch of positions.
    ///
    /// Shown as a loading indicator in the exercise widget while the DB
    /// query runs between batches.
    @Default(false) bool isLoadingBatch,

    /// Error message set when the batch load fails. Null when no error.
    String? loadError,
  }) = _BlunderTrainerState;
}
