// lib/presentation/habit_trainer/habit_trainer_constants.dart

/// Central place for every tunable constant used by the habit-trainer feature.
///
/// Keeping all thresholds and timings here means the difficulty curve and UX
/// feel can be adjusted without hunting across multiple files.  In a future
/// version these values could be surfaced in a user-facing settings screen.
library;

// ── Move-quality thresholds ───────────────────────────────────────────────────

/// Centipawn loss at or below which a player move is classified as
/// [MoveQuality.excellent] (matches or almost matches the engine's top choice).
const int kExcellentThresholdCp = 30;

/// Centipawn loss at or below which a player move is classified as
/// [MoveQuality.good] (reasonable but not the engine's preference).
const int kGoodThresholdCp = 50;

/// Centipawn loss at or below which a player move is classified as
/// [MoveQuality.inaccuracy].
const int kInaccuracyThresholdCp = 100;

/// Centipawn loss below which a player move is classified as
/// [MoveQuality.mistake]. above is a blunder
const int kMistakeThresholdCp = 200;

/// Centipawn loss above which the session pauses to show a blunder warning
/// during Habit 2.  Kept lower than [kMistakeThresholdCp] so that significant
/// mistakes also trigger the warning even if they don't reach full-blunder
/// territory.
const int kBlunderWarningThresholdCp = kInaccuracyThresholdCp;

// ── Habit-1 prediction threshold ─────────────────────────────────────────────

/// Centipawn delta at or below which a Habit-1 guess is considered "good
/// enough" to auto-advance to Habit 2 without requiring the player to tap a
/// button.  Aligned with [kMistakeThresholdCp]: any prediction miss shorter
/// than a full blunder is treated as acceptable.
///
/// This constant is mirrored as a hardcoded value in
/// [HabitTrainerState.opponentFeedbackIsGood] to avoid a circular import.  Keep the two in sync
/// if you change this value.
const int kGoodPredictionThresholdCp = kInaccuracyThresholdCp; // 500 cp

// ── UX timings ────────────────────────────────────────────────────────────────

/// Milliseconds the screen waits after a *good* Habit-1 prediction before
/// automatically activating Habit 2 in slot 2 of the message panel.
///
/// This pause gives the player time to read the success banner in slot 1
/// before slot 2 fills with the Habit-2 instruction.
const int kHabitGoodGuessPauseMs = 800;

/// Milliseconds the screen waits before automatically playing the opponent's
/// move after a non-blunder player move, so the player has time to see what
/// happened.
const int kHabitOpponentDelayMs = 600;
const int kHabitGoodMoveFeedbackPauseMs = 1500;

// ── Engine analysis parameters ────────────────────────────────────────────────

/// Number of principal variations requested from the engine per position.
/// Three variants give enough breadth to draw proportional arrows for the
/// top candidate moves in Habit 1.
const int kHabitEngineMultiPV = 3;

/// Search depth passed to the engine for each position evaluation.
/// Depth 18 balances speed and accuracy well for a training use-case.
const int kHabitEngineDepth = 18;

// ── Engine timings ────────────────────────────────────────────────────────────

/// Maximum think time (ms) for single-variant analyses (eval before/after and
/// the opponent's reply).
const int kHabitEngineMoveTime1VariantMs = 1500;

/// Maximum think time (ms) for multi-variant analyses (Habit-1 top-N opponent
/// moves).  Slightly longer to allow the engine to populate all PV lines.
const int kHabitEngineMoveTimeNVariantsMs = 2700;

/// Maximum think time (ms) for the supplementary single-variant analysis that
/// evaluates a Habit-1 guess that fell outside the pre-computed top-N list.
///
/// This budget is intentionally short: the evaluation is a UI-blocking step
/// that the player perceives as latency after dragging a piece.  Depth is
/// capped by [kHabitEngineDepth] regardless.
const int kHabitEngineMoveTimeGuessEvalMs = 1500;

/// Fallback centipawn penalty applied to a Habit-1 guess when the
/// supplementary engine call fails to return a score.
///
/// Using [kMistakeThresholdCp] + 1 guarantees the guess is always classified
/// as "bad" (triggering the feedback panel with action buttons) whenever the
/// delta cannot be computed, which is the conservative and safe choice.
const int kMissedTopNPenaltyCp = kMistakeThresholdCp + 1; // 501 cp
