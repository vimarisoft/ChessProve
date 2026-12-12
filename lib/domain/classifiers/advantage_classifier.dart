import '../entities/move_tag.dart';
import 'move_context.dart';

/// Classifies how the position stood for the user before the blunder in
/// [ctx], from the evaluation before the move converted to the user's point
/// of view. Mates fall in the extreme levels through their ±2000 cp value.
///
/// Returns [MoveTag.advantageUndetermined] when the evaluation is missing.
MoveTag classifyAdvantage(MoveContext ctx) {
  final move = ctx.move;
  final before = move.evalBefore;
  if (before == null) return MoveTag.advantageUndetermined;

  final advantage = move.isWhiteMove ? before : -before;
  final config = ctx.config;

  if (advantage >= config.advantageClearCp) {
    return MoveTag.advantageClearlyWinning;
  }
  if (advantage >= config.advantageBetterCp) return MoveTag.advantageBetter;
  if (advantage > -config.advantageBetterCp) return MoveTag.advantageEqual;
  if (advantage > -config.advantageClearCp) return MoveTag.advantageWorse;
  return MoveTag.advantageClearlyLosing;
}
