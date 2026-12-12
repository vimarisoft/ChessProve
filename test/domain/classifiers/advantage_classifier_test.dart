import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/domain/classifiers/advantage_classifier.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';

import 'test_helpers.dart';

void main() {
  MoveTag advantageOf({required int ply, int? evalBefore}) =>
      classifyAdvantage(testContext(testMove(ply, evalBefore: evalBefore)));

  group('classifyAdvantage', () {
    // Evaluation from the user's point of view -> expected tag.
    const cases = <int, MoveTag>{
      2000: MoveTag.advantageClearlyWinning,
      300: MoveTag.advantageClearlyWinning,
      299: MoveTag.advantageBetter,
      100: MoveTag.advantageBetter,
      99: MoveTag.advantageEqual,
      0: MoveTag.advantageEqual,
      -99: MoveTag.advantageEqual,
      -100: MoveTag.advantageWorse,
      -299: MoveTag.advantageWorse,
      -300: MoveTag.advantageClearlyLosing,
      -2000: MoveTag.advantageClearlyLosing,
    };

    for (final entry in cases.entries) {
      test('White at ${entry.key} cp', () {
        expect(advantageOf(ply: 5, evalBefore: entry.key), entry.value);
      });
      // The stored evaluation is from White's side, so Black flips the sign.
      test('Black at ${entry.key} cp (stored as ${-entry.key})', () {
        expect(advantageOf(ply: 6, evalBefore: -entry.key), entry.value);
      });
    }

    test('missing evaluation is undetermined', () {
      expect(advantageOf(ply: 5), MoveTag.advantageUndetermined);
    });

    group('sample game  (user plays Black)', () {
      test('3...Bc5 starts from an equal position', () {
        expect(advantageOf(ply: 6, evalBefore: -50), MoveTag.advantageEqual);
      });

      test('24...Rxe2 throws away a winning position', () {
        expect(
          advantageOf(ply: 48, evalBefore: -351),
          MoveTag.advantageClearlyWinning,
        );
      });
    });
  });
}
