import 'dart:math' as math;

import 'package:chess_prove/core/config/classification_config.dart';
import 'package:chess_prove/domain/classifiers/advantage_classifier.dart';
import 'package:chess_prove/domain/classifiers/clock_classifier.dart';
import 'package:chess_prove/domain/classifiers/move_context.dart';
import 'package:chess_prove/domain/classifiers/puzzle_themes_classifier.dart';
import 'package:chess_prove/domain/entities/clock.dart';

import '../entities/game_move.dart';
import '../entities/game_move_annotation.dart';
import '../entities/move_tag.dart';
import 'material_loss_classifier.dart';
import 'origin_classifier.dart';

/// Tags assigned to an analyzed blunder: one per [MoveTagCategory].
/// A new category is added by writing its classifier and listing it here.

Set<MoveTag> classifyBlunder(MoveContext ctx) {
  final origin = classifyOrigin(ctx);
  return {
    origin,
    classifyMaterialLoss(ctx, origin: origin),
    classifyAdvantage(ctx),
    classifyClockSituation(ctx),
    classifyThinkTime(ctx),
    // Multi-occurrence: one tag per detected puzzle theme (tactical and
    // endgame) across the reconstructed line.
    ...classifyPuzzleThemes(ctx, origin: origin),
  };
}

/// Returns the user's blunders in [moves], each with its annotation
/// carrying the classification tags. Pure: it needs no repository.
List<GameMove> classifyGameBlunders(
  List<GameMove> moves, {
  required bool isUserWhite,
  Clock? clock,
  ClassificationConfig config = const ClassificationConfig(),
}) => [
  for (final (index, move) in moves.indexed)
    if (move.isUserMove(isUserWhite) && move.judgmentName == 'Blunder')
      move.withAnnotations(
        (move.gameMoveAnnotation ??
                GameMoveAnnotation(
                  gameId: move.gameId,
                  moveNumber: move.moveNumber,
                  halfMove: move.halfMove,
                ))
            .copyWith(
              tags: classifyBlunder(
                MoveContext(
                  move: move,
                  config: config,
                  clock: clock,
                  previousOwn: index >= 2 ? moves[index - 2] : null,
                  // Opponent's move at N-1, needed by missed opportunities.
                  previousMove: index >= 1 ? moves[index - 1] : null,
                  // Real continuation from N+1, bounded to a prefix so we do
                  // not scan the rest of the game.
                  followingMoves: moves.sublist(
                    index + 1,
                    math.min(index + 1 + kMaxFollowingPlies, moves.length),
                  ),
                ),
              ),
            ),
      ),
];
