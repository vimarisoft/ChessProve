// lib/presentation/habit_trainer/opponent_move_outcome.dart
import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/game_move.dart';

/// What the notifier should do once the opponent's move is on the board.
///
/// Sealed so the notifier's `switch` is exhaustive.
sealed class OpponentMoveOutcome {
  const OpponentMoveOutcome({required this.fen, required this.history});

  /// Position after the opponent's move.
  final String fen;

  /// Moves played so far, including the opponent's.
  final List<GameMove> history;
}

/// Checkmate, stalemate or no legal moves: the game is over.
class GameOverOutcome extends OpponentMoveOutcome {
  const GameOverOutcome({required super.fen, required super.history});
}

/// The opponent gives check, so there is no reply to guess: Habit 1 is skipped.
class CheckOutcome extends OpponentMoveOutcome {
  const CheckOutcome({required super.fen, required super.history});
}

/// A regular continuation: both habits apply.
class NormalOutcome extends OpponentMoveOutcome {
  const NormalOutcome({required super.fen, required super.history});
}

/// Plays [uci] on [fen], appends it to [history] and classifies the result.
///
/// Pure chess logic with no engine access. Throws if [uci] is empty or illegal.
OpponentMoveOutcome applyOpponentMove({
  required String fen,
  required List<GameMove> history,
  required String uci,
}) {
  if (uci.isEmpty) throw Exception('Engine returned no move for: $fen');

  final newFen = chess_utils.fenAfterMove(fen, uci);
  if (newFen == null) {
    throw Exception('Illegal opponent move produced null FEN: $uci');
  }

  final newHistory = [
    ...history,
    chess_utils.buildGameMove(uci: uci, fen: fen),
  ];
  final position = Chess.fromSetup(Setup.parseFen(newFen));

  if (position.isGameOver) {
    return GameOverOutcome(fen: newFen, history: newHistory);
  }
  if (position.isCheck) return CheckOutcome(fen: newFen, history: newHistory);
  return NormalOutcome(fen: newFen, history: newHistory);
}
