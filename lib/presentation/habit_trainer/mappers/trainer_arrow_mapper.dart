import 'package:chessground/chessground.dart';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chess_prove/presentation/shared/utils/engine_arrow_shapes.dart';

import '../habit_trainer_state.dart';

// ── Arrow mapper ──────────────────────────────────────────────────────────────

/// Maps a [HabitTrainerState] to the engine arrow overlays shown on the board.
///
/// Arrows are only rendered when the player has explicitly toggled them on via
/// the "Show" button — the widget is responsible for gating the
/// call with that boolean flag.
///
/// ## Phase → arrow set
///
/// * [showingOpponentFeedback] — proportional arrows for each top-N engine
///   variant, plus a blue arrow for the player's guess when it differs from
///   the engine's best move.
/// * [showingBlunderWarning] — proportional arrows from the pre-move engine
///   variants (showing what the engine would have recommended instead), plus a
///   red arrow highlighting the player's actual blundered move.
/// * All other phases — empty set.
abstract final class TrainerArrowMapper {
  /// Returns the [ISet] of [Shape] overlays for the current phase.
  ///
  /// Returns an empty set when no arrows should be shown.
  static ISet<Shape> arrowShapes(HabitTrainerState state) {
    switch (state.phase) {
      case HabitTrainerPhase.habit12ShowingOpponentFeedback:
        if (state.habit1OpponentAnalysisResult == null) return ISet();

        // Proportional arrows sized by the engine's score for each variant.
        final engineArrows = buildProportionalArrows(
          variants: state.habit1OpponentAnalysisResult!.variants,
        );

        // Blue arrow for the player's guess when it differs from the best move.
        final guess = state.habit1GuessedOpponentUci;
        final top = state.habit1OpponentAnalysisResult?.topUci;
        if (guess != null && guess != top) {
          return engineArrows.union(
            buildSingleArrow(uci: guess, color: Colors.red),
          );
        }
        return engineArrows;

      case HabitTrainerPhase.habit22ShowingBlunderWarning:
        if (state.habit2PreMoveAnalysisResult != null) {
          // Proportional arrows showing what the engine recommended before
          // the player's move.
          final engineArrows = buildProportionalArrows(
            variants: state.habit2PreMoveAnalysisResult!.variants,
          );
          // Red arrow marking the player's actual blundered move.
          final blunderArrow = state.habit2PlayedMoveUci != null
              ? buildSingleArrow(
                  uci: state.habit2PlayedMoveUci!,
                  color: Colors.redAccent,
                )
              : ISet<Shape>();
          return engineArrows.union(blunderArrow);
        }
        // Fallback: only the red blunder arrow when no pre-move variants exist.
        return buildSingleArrow(
          uci: state.habit2PlayedMoveUci,
          color: Colors.redAccent,
        );

      default:
        return ISet();
    }
  }
}
