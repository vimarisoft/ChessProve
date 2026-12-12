import 'package:chess_prove/core/config/classification_config.dart';
import 'package:chess_prove/domain/classifiers/move_context.dart';
import 'package:chess_prove/domain/entities/clock.dart';
import 'package:chess_prove/domain/entities/game_move.dart';

/// Blitz 5+3, the time control of the sample game.
const blitzClock = Clock(initial: 300, increment: 3);

/// Move number and side derive from [ply] (1 = White's first move).
GameMove testMove(
  int ply, {
  int? evalBefore,
  int? clockCentis,
  String? judgmentName,
}) => GameMove(
  gameId: 'test',
  moveNumber: (ply + 1) ~/ 2,
  halfMove: (ply - 1) % 2,
  san: 'e4',
  evalBefore: evalBefore,
  clockCentis: clockCentis,
  judgmentName: judgmentName,
);

MoveContext testContext(GameMove move, {Clock? clock, GameMove? previousOwn}) =>
    MoveContext(
      move: move,
      config: const ClassificationConfig(),
      clock: clock,
      previousOwn: previousOwn,
    );
