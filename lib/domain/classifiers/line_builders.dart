import 'move_context.dart';

/// A line of alternating SAN plies starting from [fen]. The last ply is
/// always played by the point-of-view side (see [buildLine]).
typedef ClassifierLine = ({String fen, List<String> moves});

/// Line of a missed opportunity: the position before the opponent's error,
/// the error itself, then the engine's variation from the position *after*
/// it. That variation shows how the error could have been punished.
///
/// `move.variation` already starts with `move.best` in SAN, so it is used
/// as-is. Returns null when the opponent's move or the variation is missing.
ClassifierLine? buildVariationLine(MoveContext ctx) {
  final prev = ctx.previousMove;
  final fen = prev?.fenBefore;
  final prevSan = prev?.san;
  final variation = ctx.move.variation;
  if (fen == null || prevSan == null || prevSan.isEmpty) return null;
  if (variation == null || variation.isEmpty) return null;

  final pv = variation.split(' ').where((s) => s.isNotEmpty).toList();
  if (pv.isEmpty) return null;

  return buildLine(fen, [prevSan, ...pv]);
}

/// Builds a line whose last ply is played by the point-of-view side (odd
/// index): a trailing ply by the other side is dropped. Returns null when
/// fewer than two plies remain.
ClassifierLine? buildLine(String fen, List<String> moves) {
  final trimmed = moves.length.isEven
      ? moves
      : moves.sublist(0, moves.length - 1);
  return trimmed.length < 2 ? null : (fen: fen, moves: trimmed);
}
