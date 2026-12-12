import 'package:chess_prove/domain/entities/clock.dart';

import '../../core/config/classification_config.dart';
import '../entities/game_move.dart';

/// Everything a classifier may read about the move it classifies.
class MoveContext {
  const MoveContext({
    required this.move,
    required this.config,
    this.clock,
    this.previousOwn,
    this.previousMove,
    this.followingMoves = const [],
  });
  final GameMove move;
  final ClassificationConfig config;

  /// Time control of the game; null when unknown.
  final Clock? clock;

  /// The user's previous move (N-2), null for the user's first move.
  final GameMove? previousOwn;

  /// The opponent's move immediately before [move] (N-1). Null on the very
  /// first ply. Used to reconstruct the tactical line for a missed
  /// opportunity: the opponent erred at N-1 and the user failed to punish it.
  final GameMove? previousMove;

  /// The moves played after [move], in order (N+1, N+2, ...), truncated to a
  /// bounded prefix by the caller. Used to reconstruct the tactical line for
  /// an own blunder: it contains the opponent's actual punishment.
  final List<GameMove> followingMoves;
}
