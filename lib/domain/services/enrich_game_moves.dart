import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/division.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';

/// Fills the derived fields of [moves]: FEN before each move, UCI, material
/// balances (up to six half-moves ahead and two behind) and game phase.
/// Pure: it replays the game locally and touches no repository.
List<GameMove> enrichGameMoves(Game game, List<GameMove> moves) {
  final initialFen = game.initialFen ?? chess_utils.initialFen;
  final steps = chess_utils.replayGame(moves, initialFen: initialFen);

  final fensAfter = [for (final s in steps) s.fenAfter];
  // fensBefore[i] is the board before move i is played. It has one entry
  // more than fensAfter; moves past the replayed range get null values.
  final fensBefore = [initialFen, ...fensAfter];
  final materialAfter = fensAfter
      .map(chess_utils.evaluateMaterialFromFEN)
      .toList();
  final materialBefore = fensBefore
      .map(chess_utils.evaluateMaterialFromFEN)
      .toList();

  return [
    for (var i = 0; i < moves.length; i++)
      moves[i].copyWith(
        fenBefore: _at(fensBefore, i),
        uci: i < steps.length ? steps[i].uci : null,
        materialBefore: _at(materialBefore, i),
        materialBefore2: _at(materialBefore, i - 1),
        materialBefore3: _at(materialBefore, i - 2),
        materialAfter: _at(materialAfter, i),
        materialAfter2: _at(materialAfter, i + 1),
        materialAfter3: _at(materialAfter, i + 2),
        materialAfter4: _at(materialAfter, i + 3),
        materialAfter5: _at(materialAfter, i + 4),
        materialAfter6: _at(materialAfter, i + 5),
        materialAfter7: _at(materialAfter, i + 6),
        // Games without division data stay in the opening phase.
        phase: game.division?.phaseForPly(moves[i].ply) ?? GamePhase.opening,
      ),
  ];
}

/// Element at [index], or null when it is out of range.
T? _at<T>(List<T> values, int index) =>
    index >= 0 && index < values.length ? values[index] : null;
