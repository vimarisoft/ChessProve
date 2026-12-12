// lib/presentation/habit_trainer/mapper/trainer_message_mapper.dart

import 'package:chess_prove/presentation/shared/l10n.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';
import 'package:chess_prove/presentation/shared/widgets/trainer_message_panel.dart';

import '../habit_trainer_state.dart';

/// Maps a [HabitTrainerState] to the two [TrainerFeedbackResult] slots shown
/// in [TrainerMessagePanel].
///
/// Keeping this logic outside the widget tree means the screen widgets stay
/// purely declarative: they receive data and render it, without any
/// phase-switch reasoning embedded in their build methods.
///
/// ## Slot semantics
///
/// * **Slot 1** — Habit-1 prediction result.  Populated once the player
///   submits a guess and remains visible throughout Habit 2 so both messages
///   coexist on screen.  Returns null before any guess has been made.
///
/// * **Slot 2** — Habit-2 instruction or feedback.  Shows the phase-specific
///   instruction during [guessingOpponentMove] and [waitingForPlayerMove], the
///   centipawn loss during [showingBlunderWarning] or [showingGoodMoveFeedback],
///   and a neutral "analyzing" indicator during engine-busy phases.
abstract final class TrainerMessageMapper {
  // ── Slot 1 — Habit-1 prediction result ─────────────────────────────────────

  /// Returns the [TrainerFeedbackResult] for slot 1, or null when no Habit-1
  /// result is available yet.
  ///
  /// The slot is populated for the following phases (once a guess exists):
  /// [showingOpponentFeedback], [waitingForPlayerMove], [evaluating],
  /// [showingBlunderWarning], [showingGoodMoveFeedback], [applyingOpponentMove].
  ///
  /// A good prediction (delta within the acceptable threshold) shows a success
  /// banner; a bad prediction shows an error banner with the centipawn delta.
  static TrainerFeedbackResult? slot1(HabitTrainerState state) {
    final l10n = currentL10n();
    switch (state.phase) {
      case HabitTrainerPhase.habit1Evaluating:
      case HabitTrainerPhase.habit2Evaluating:
        return TrainerFeedbackResult(
          quality: MoveQuality.good,
          title: l10n.trainerAnalyzing,
        );

      case HabitTrainerPhase.habit12ShowingOpponentFeedback:
      case HabitTrainerPhase.habit21WaitingForPlayerMove:
        final result = state.habit1OpponentGuessEvaluationResult;
        if (result == null) {
          return null;
        }
        if (result.quality == MoveQuality.excellent) {
          return TrainerFeedbackResult(
            quality: MoveQuality.excellent,
            title: l10n.trainerGreatPrediction,
          );
        }
        if (result.quality == MoveQuality.good ||
            result.quality == MoveQuality.inaccuracy) {
          return TrainerFeedbackResult(
            quality: result.quality,
            title: l10n.trainerGoodPrediction(
              result.cpLoss.asPawnsStringOrEmpty,
            ),
          );
        }
        // Bad prediction: mistake or blunder
        return TrainerFeedbackResult(
          quality: result.quality,
          title: l10n.trainerBetterMovesExist(
            result.cpLoss.asPawnsStringOrEmpty,
          ),
        );
      case HabitTrainerPhase.habit11GuessingOpponentMove:
      case HabitTrainerPhase.habit22ShowingBlunderWarning:
      case HabitTrainerPhase.habit23showingGoodMoveFeedback:
      case HabitTrainerPhase.applyingOpponentMove:
        final result = state.habit2PlayedMoveEvaluationResult;

        if (result == null) {
          //error in analysis or first move
          return null;
        }
        if (result.quality == MoveQuality.excellent) {
          return TrainerFeedbackResult(
            quality: MoveQuality.excellent,
            title: l10n.trainerGreatMove,
          );
        }
        if (result.quality == MoveQuality.good ||
            result.quality == MoveQuality.inaccuracy) {
          return TrainerFeedbackResult(
            quality: result.quality,
            title: l10n.trainerGoodMove(result.cpLoss.asPawnsStringOrEmpty),
          );
        }
        // Bad prediction: mistake or blunder
        return TrainerFeedbackResult(
          quality: result.quality,
          title: l10n.trainerBetterMovesExist(
            result.cpLoss.asPawnsStringOrEmpty,
          ),
        );

      case HabitTrainerPhase.pickingSide:
      case HabitTrainerPhase.gameOver:
      case HabitTrainerPhase.error:
      case HabitTrainerPhase.navigatingBackwards:
        return null;
    }
  }

  // ── Slot 2 — Habit-2 instruction or feedback ────────────────────────────────

  /// Returns the [TrainerFeedbackResult] for slot 2, or null when no message
  /// is appropriate for the current phase.
  ///
  /// Phase mapping:
  ///
  /// * [guessingOpponentMove] — instruction to drag the opponent's best move.
  /// * [waitingForPlayerMove] — instruction to choose a verified move.
  /// * [showingBlunderWarning] — centipawn loss from the snapshot fields.
  /// * [showingGoodMoveFeedback] — positive quality feedback with optional delta.
  /// * [loadingEngine] / [evaluating] / [applyingOpponentMove] — neutral
  ///   "analyzing" indicator while the engine is busy.
  /// * All other phases — null (empty slot).
  static TrainerFeedbackResult? slot2(HabitTrainerState state) {
    final l10n = currentL10n();
    return switch (state.phase) {
      // Habit 1: instruct the player to drag the opponent's best move.
      HabitTrainerPhase.habit11GuessingOpponentMove => TrainerFeedbackResult(
        quality: MoveQuality.good,
        title: l10n.trainerStep1Prompt,
      ),

      // Habit 2: instruct the player to evaluate and make their move.
      HabitTrainerPhase.habit21WaitingForPlayerMove => TrainerFeedbackResult(
        quality: MoveQuality.good,
        title: l10n.trainerStep2Prompt,
      ),

      // Engine-busy phases: neutral indicator while waiting for analysis.
      HabitTrainerPhase.habit23showingGoodMoveFeedback ||
      HabitTrainerPhase.applyingOpponentMove => TrainerFeedbackResult(
        quality: MoveQuality.good,
        title: l10n.trainerComputingOpponentMove,
      ),

      HabitTrainerPhase.gameOver => TrainerFeedbackResult(
        quality: MoveQuality.good,
        title: l10n.trainerGameOver,
      ),

      // All other phases: no content in slot 2.
      _ => null,
    };
  }
}
