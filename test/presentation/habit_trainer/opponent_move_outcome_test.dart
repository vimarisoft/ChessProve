// test/presentation/habit_trainer/opponent_move_outcome_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/presentation/habit_trainer/opponent_move_outcome.dart';

const _start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

void main() {
  test('a regular move is a normal outcome with the move in the history', () {
    final outcome = applyOpponentMove(fen: _start, history: [], uci: 'e2e4');

    expect(outcome, isA<NormalOutcome>());
    expect(outcome.history, hasLength(1));
    expect(outcome.fen, startsWith('rnbqkbnr/pppppppp/8/8/4P3/8/'));
  });

  test('a move that gives check is a check outcome', () {
    // 1.e4 f6 2.Qh5+
    const fen = 'rnbqkbnr/ppppp1pp/5p2/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2';

    expect(
      applyOpponentMove(fen: fen, history: [], uci: 'd1h5'),
      isA<CheckOutcome>(),
    );
  });

  test('checkmate is a game over outcome', () {
    // 1.f3 e5 2.g4 Qh4#
    const fen = 'rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2';

    expect(
      applyOpponentMove(fen: fen, history: [], uci: 'd8h4'),
      isA<GameOverOutcome>(),
    );
  });

  test('an empty or illegal move throws', () {
    expect(
      () => applyOpponentMove(fen: _start, history: [], uci: ''),
      throwsException,
    );
    expect(
      () => applyOpponentMove(fen: _start, history: [], uci: 'e2e5'),
      throwsException,
    );
  });
}
