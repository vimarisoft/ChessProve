import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/data/repositories/lichess_api_repository_impl.dart';
import 'package:chess_prove/domain/entities/game_move.dart';

void main() {
  group('parseMovesFromJson mate window', () {
    test('a mate for White counts as +kMatePenaltyCp in the next move', () {
      final moves = parseMovesFromJson({
        'moves': 'e4 e5 Qh5 Nc6',
        'analysis': [
          {'eval': 20},
          {'eval': 10},
          {'mate': 3}, // after 2.Qh5: White mates in 3
          {'mate': 2},
        ],
      }, 'g');

      // The raw Lichess value is kept untouched...
      expect(moves[2].evalAfter, isNull);
      expect(moves[2].mateAfter, 3);
      // ...but the rolling window sees a decisive evaluation.
      expect(moves[3].evalBefore, kMatePenaltyCp);
      expect(moves[3].mateBefore, 3);
    });

    test('a mate for Black counts as -kMatePenaltyCp', () {
      final moves = parseMovesFromJson({
        'moves': 'e4 e5 Qh5 Nc6',
        'analysis': [
          {'eval': 20},
          {'eval': 10},
          {'mate': -3},
          {'mate': -2},
        ],
      }, 'g');

      expect(moves[3].evalBefore, -kMatePenaltyCp);
    });

    test('the mate value travels through evalBefore2 and evalBefore3', () {
      final moves = parseMovesFromJson({
        'moves': 'e4 e5 Qh5 Nc6 Bc4 Nf6',
        'analysis': [
          {'eval': 20},
          {'eval': 10},
          {'mate': 3},
          {'mate': 2},
          {'mate': 1},
          {'eval': 0},
        ],
      }, 'g');

      // Move 5 (index 4): the mate after index 2 is two half-moves back.
      expect(moves[4].evalBefore2, kMatePenaltyCp);
      // Move 6 (index 5): it is three half-moves back.
      expect(moves[5].evalBefore3, kMatePenaltyCp);
    });
  });
}
