import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;

/// ### Parameters
///
/// * [blunderMove] The blunder move
/// * [bestMove] — The best move in the position
/// Returns an [ISet] of [Shape] suitable for [ChessBoardWidget.shapes].
ISet<Shape> buildBlunderArrowShapes(Move blunderMove, Move? bestMove) {
  final shapes = <Shape>{};
  shapes.add(
    Arrow(
      color: Colors.red,
      orig: chess_utils.moveFrom(blunderMove),
      dest: blunderMove.to,
      scale: 0.8,
    ),
  );

  if (bestMove != null) {
    shapes.add(
      Arrow(
        color: Colors.green,
        orig: chess_utils.moveFrom(bestMove),
        dest: bestMove.to,
        scale: 0.8,
      ),
    );
  }
  return ISet(shapes);
}
