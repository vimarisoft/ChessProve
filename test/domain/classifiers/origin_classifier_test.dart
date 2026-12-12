import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/core/config/classification_config.dart';
import 'package:chess_prove/domain/classifiers/move_context.dart';
import 'package:chess_prove/domain/classifiers/origin_classifier.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';

/// Builds a move with only the evaluations [classifyOrigin] reads.
/// [halfMove] 0 = the user plays White, 1 = the user plays Black.
MoveContext _moveContext({
  required int halfMove,
  int? evalBefore,
  int? evalBefore2,
  int? evalBefore3,
  String? judgmentComment,
}) => MoveContext(
  move: GameMove(
    gameId: 'test',
    moveNumber: 1,
    halfMove: halfMove,
    san: 'e4',
    evalBefore: evalBefore,
    evalBefore2: evalBefore2,
    evalBefore3: evalBefore3,
    judgmentComment: judgmentComment,
  ),
  config: ClassificationConfig(),
);

void main() {
  group('classifyOrigin', () {
    test(
      'own error on the first plies, when earlier evaluations are missing',
      () {
        final ctx = _moveContext(
          halfMove: 0, // White
          evalBefore: -150,
          evalBefore2: 20,
          evalBefore3: null, // the starting position has no evaluation
        );
        expect(classifyOrigin(ctx), MoveTag.originOwn);
      },
    );
    test(
      'missed opportunity: opponent worsened by 200 cp, user did not (white user)',
      () {
        // Black worsens when the eval RISES.
        final move = _moveContext(
          halfMove: 0,
          evalBefore: 200,
          evalBefore2: 0,
          evalBefore3: 0,
        );
        expect(classifyOrigin(move), MoveTag.originOpponentErrorMissed);
      },
    );

    test(
      'own error: opponent worsened but user had worsened in n-2 (white user)',
      () {
        // User dropped 300 cp in n-2, so the opponent's +200 only gives it back.
        final move = _moveContext(
          halfMove: 0,
          evalBefore: -100,
          evalBefore2: -300,
          evalBefore3: 0,
        );
        expect(classifyOrigin(move), MoveTag.originOwn);
      },
    );

    test(
      'missed opportunity: opponent worsened by 200 cp, user did not (black user)',
      () {
        // White worsens when the eval DROPS.
        final move = _moveContext(
          halfMove: 1,
          evalBefore: -200,
          evalBefore2: 0,
          evalBefore3: 0,
        );
        expect(classifyOrigin(move), MoveTag.originOpponentErrorMissed);
      },
    );

    test(
      'own error: opponent worsened but user had worsened in n-2 (black user)',
      () {
        final move = _moveContext(
          halfMove: 1,
          evalBefore: 100,
          evalBefore2: 300,
          evalBefore3: 0,
        );
        expect(classifyOrigin(move), MoveTag.originOwn);
      },
    );

    test('own error: opponent did not worsen by 200 cp', () {
      final move = _moveContext(
        halfMove: 0,
        evalBefore: -100,
        evalBefore2: 0,
        evalBefore3: 0,
      );
      expect(classifyOrigin(move), MoveTag.originOwn);
    });

    test('own error: opponent swing of 199 cp is below the threshold', () {
      final move = _moveContext(
        halfMove: 0,
        evalBefore: 199,
        evalBefore2: 0,
        evalBefore3: 0,
      );
      expect(classifyOrigin(move), MoveTag.originOwn);
    });

    test('unclassified when evalBefore is null', () {
      final move = _moveContext(
        halfMove: 0,
        evalBefore: null,
        evalBefore2: 0,
        evalBefore3: 0,
      );
      expect(classifyOrigin(move), MoveTag.originUnclassified);
    });

    test('own when evalBefore2 is null (first plies of the game)', () {
      final move = _moveContext(
        halfMove: 0,
        evalBefore: -200,
        evalBefore2: null,
        evalBefore3: null,
      );
      expect(classifyOrigin(move), MoveTag.originOwn);
    });

    test('own when evalBefore3 is null (first plies of the game)', () {
      final move = _moveContext(
        halfMove: 0,
        evalBefore: -200,
        evalBefore2: 0,
        evalBefore3: null,
      );
      expect(classifyOrigin(move), MoveTag.originOwn);
    });
    // 18. Qxg4 (White): Qxh7# was mate in 1, but 17. Nf6+ already dropped
    // the user from 202 to -191, so the evaluations alone say own error.
    test('missed opportunity: Lichess reports a lost forced mate', () {
      final ctx = _moveContext(
        halfMove: 0,
        evalBefore: 2000,
        evalBefore2: -191,
        evalBefore3: 202,
        judgmentComment: 'Lost forced checkmate sequence. Qxh7# was best.',
      );
      expect(classifyOrigin(ctx), MoveTag.originOpponentErrorMissed);
    });

    test('own error: same evaluations without the lost-mate comment', () {
      final ctx = _moveContext(
        halfMove: 0,
        evalBefore: 2000,
        evalBefore2: -191,
        evalBefore3: 202,
      );
      expect(classifyOrigin(ctx), MoveTag.originOwn);
    });

    test('unclassified when evalBefore is null', () {
      final move = _moveContext(
        halfMove: 0,
        evalBefore: null,
        evalBefore2: 0,
        evalBefore3: 0,
      );
      expect(classifyOrigin(move), MoveTag.originUnclassified);
    });
  });
}
