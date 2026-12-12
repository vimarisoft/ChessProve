import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;

import '../entities/game_move.dart';
import '../entities/move_tag.dart';
import 'line_builders.dart';
import 'move_context.dart';

/// Loss tags by depth: index `i` means "realized on the i + 1 reply".
const _lossTags = [
  MoveTag.lossInOneMove,
  MoveTag.lossInTwoMoves,
  MoveTag.lossInThreeMoves,
];

/// White-perspective material balances of consecutive positions, plus the
/// side that is the victim of the material swing.
///
/// `balances[0]` is the position before the victim's move, `balances[1]`
/// right after it, `balances[2]` after the reply, and so on. A null entry
/// means the line ended before that point.
typedef _MaterialTrace = ({bool victimIsWhite, List<int?> balances});

/// Classifies in how many replies the material swing around the blunder in
/// [ctx] is realized, ignoring swings recovered right afterwards (those are
/// exchanges, not blunders).
///
/// The source of the balances depends on [origin]:
/// - Own blunder: the user is the victim; balances come from the real game.
/// - Missed opportunity: the opponent's previous move is the victim; balances
///   come from the engine's variation, so the tag tells in how many moves the
///   user could have won material.
///
/// Returns:
/// - [MoveTag.lossInOneMove] / [MoveTag.lossInTwoMoves] /
///   [MoveTag.lossInThreeMoves]: a significant swing happens on the first,
///   second or third reply and is not recovered on the following turn.
/// - [MoveTag.lossNone]: no significant swing within that horizon.
/// - [MoveTag.lossUndetermined]: the material data is missing or the
///   variation cannot be replayed.
MoveTag classifyMaterialLoss(MoveContext ctx, {required MoveTag origin}) {
  final trace = origin == MoveTag.originOpponentErrorMissed
      ? _traceFromVariation(ctx)
      : _traceFromGame(ctx.move);
  if (trace == null) return MoveTag.lossUndetermined;

  final threshold = ctx.config.lossThresholdCp;
  // Convert to the victim's point of view: positive means victim is ahead.
  final advantage = [
    for (final b in trace.balances)
      b == null ? null : (trace.victimIsWhite ? b : -b),
  ];
  int? at(int i) => i < advantage.length ? advantage[i] : null;

  final before = at(0);
  if (before == null || at(1) == null) return MoveTag.lossUndetermined;

  for (final (i, tag) in _lossTags.indexed) {
    final beforeReply = at(2 * i + 1);
    final afterReply = at(2 * i + 2);
    if (beforeReply == null || afterReply == null) continue;

    // The reply itself must win material and the total must be significant.
    final isSignificant =
        beforeReply - afterReply >= threshold &&
        before - afterReply >= threshold;
    if (!isSignificant) continue;

    // No further move (line or game ended): the loss is permanent.
    // Otherwise it must still be significant after the victim's next turn;
    // if it was recovered, it was just an exchange.
    final recovered = at(2 * i + 3);
    if (recovered == null || before - recovered >= threshold) return tag;
  }
  return MoveTag.lossNone;
}

/// Balances stored in the move by `enrichGameMoves`; the victim is its mover.
_MaterialTrace _traceFromGame(GameMove move) => (
  victimIsWhite: move.isWhiteMove,
  balances: [
    move.materialBefore,
    move.materialAfter,
    move.materialAfter2,
    move.materialAfter3,
    move.materialAfter4,
    move.materialAfter5,
    move.materialAfter6,
    move.materialAfter7,
  ],
);

/// Balances computed by replaying the engine's variation; the victim is the
/// opponent who moved just before. Null when the line is missing or a ply
/// cannot be replayed (missing data, not the end of the line).
_MaterialTrace? _traceFromVariation(MoveContext ctx) {
  final prev = ctx.previousMove;
  final line = buildVariationLine(ctx);
  if (prev == null || line == null) return null;

  final steps = chess_utils.replaySans(line.moves, initialFen: line.fen);
  if (steps.length < line.moves.length) return null;

  final fens = [line.fen, for (final step in steps) step.fenAfter];
  return (
    victimIsWhite: prev.isWhiteMove,
    balances: fens.map(chess_utils.evaluateMaterialFromFEN).toList(),
  );
}
