import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/domain/classifiers/clock_classifier.dart';
import 'package:chess_prove/domain/entities/clock.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';

import 'test_helpers.dart';

void main() {
  group('classifyClockSituation', () {
    // Stored clocks include the move's increment: remaining = clock - inc.
    MoveTag situation(Clock? clock, {int? remaining, int? clockCentis}) {
      final centis =
          clockCentis ??
          (remaining == null
              ? null
              : remaining + (clock?.increment ?? 0) * 100);
      return classifyClockSituation(
        testContext(testMove(5, clockCentis: centis), clock: clock),
      );
    }

    test('blitz 5+3: limits at 3360 and 10500 cs', () {
      expect(situation(blitzClock, remaining: 3359), MoveTag.clockCritical);
      expect(situation(blitzClock, remaining: 3360), MoveTag.clockLow);
      expect(situation(blitzClock, remaining: 10499), MoveTag.clockLow);
      expect(situation(blitzClock, remaining: 10500), MoveTag.clockComfortable);
    });

    test('bullet 1+0: the minimum floor applies to the critical limit', () {
      const bullet = Clock(initial: 60, increment: 0);
      expect(situation(bullet, remaining: 499), MoveTag.clockCritical);
      expect(situation(bullet, remaining: 500), MoveTag.clockLow);
      expect(situation(bullet, remaining: 1499), MoveTag.clockLow);
      expect(situation(bullet, remaining: 1500), MoveTag.clockComfortable);
    });

    test('unknown without clock or move time', () {
      expect(situation(null, remaining: 5000), MoveTag.clockUnknown);
      expect(situation(blitzClock), MoveTag.clockUnknown);
    });

    test('sample game: 3...Bc5 with 298 s left is comfortable', () {
      expect(
        situation(blitzClock, clockCentis: 30171),
        MoveTag.clockComfortable,
      );
    });
  });

  group('classifyThinkTime', () {
    // Previous own move at 30000 cs; budget per move in 5+3 is 1050 cs.
    MoveTag think({int? spent, Clock? clock = blitzClock}) {
      return classifyThinkTime(
        testContext(
          testMove(5, clockCentis: spent == null ? null : 30000 + 300 - spent),
          clock: clock,
          previousOwn: testMove(3, clockCentis: 30000),
        ),
      );
    }

    test('limits at 105 and 2100 cs', () {
      expect(think(spent: 104), MoveTag.thinkInstant);
      expect(think(spent: 105), MoveTag.thinkNormal);
      expect(think(spent: 2100), MoveTag.thinkNormal);
      expect(think(spent: 2101), MoveTag.thinkLong);
    });

    test('unknown without clock, move time or previous clock', () {
      expect(think(spent: 500, clock: null), MoveTag.thinkUnknown);
      expect(think(), MoveTag.thinkUnknown);
      expect(
        classifyThinkTime(
          testContext(
            testMove(5, clockCentis: 30000),
            clock: blitzClock,
            previousOwn: testMove(3),
          ),
        ),
        MoveTag.thinkUnknown,
      );
    });

    group('sample game ', () {
      test('first move uses the initial time (2.97 s spent)', () {
        final result = classifyThinkTime(
          testContext(testMove(1, clockCentis: 30003), clock: blitzClock),
        );
        expect(result, MoveTag.thinkNormal);
      });

      test('3...Bc5 spent 3.4 s', () {
        final result = classifyThinkTime(
          testContext(
            testMove(6, clockCentis: 30171),
            clock: blitzClock,
            previousOwn: testMove(4, clockCentis: 30211),
          ),
        );
        expect(result, MoveTag.thinkNormal);
      });

      test('24...Rxe2 spent 6.36 s', () {
        final result = classifyThinkTime(
          testContext(
            testMove(48, clockCentis: 25499),
            clock: blitzClock,
            previousOwn: testMove(46, clockCentis: 25835),
          ),
        );
        expect(result, MoveTag.thinkNormal);
      });
    });
  });
}
