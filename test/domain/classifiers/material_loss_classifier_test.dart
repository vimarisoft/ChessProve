import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/core/config/classification_config.dart';
import 'package:chess_prove/domain/classifiers/material_loss_classifier.dart';
import 'package:chess_prove/domain/classifiers/move_context.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';

MoveTag _classify(MoveContext ctx) =>
    classifyMaterialLoss(ctx, origin: MoveTag.originOwn);

/// Builds a move with only the material fields [_classify] reads.
/// Balances are White-perspective centipawns and default to 0; pass an
/// explicit null to simulate a game that ended before that point.
MoveContext _moveContext({
  required int halfMove,
  int? materialBefore = 0,
  int? materialAfter = 0,
  int? materialAfter2 = 0,
  int? materialAfter3 = 0,
  int? materialAfter4 = 0,
  int? materialAfter5 = 0,
  int? materialAfter6 = 0,
  int? materialAfter7 = 0,
}) => MoveContext(
  move: GameMove(
    gameId: 'test',
    moveNumber: 1,
    halfMove: halfMove,
    san: 'e4',
    materialBefore: materialBefore,
    materialAfter: materialAfter,
    materialAfter2: materialAfter2,
    materialAfter3: materialAfter3,
    materialAfter4: materialAfter4,
    materialAfter5: materialAfter5,
    materialAfter6: materialAfter6,
    materialAfter7: materialAfter7,
  ),
  config: const ClassificationConfig(),
);

void main() {
  // Black to move; its king move leaves the queen on d5 hanging to Rd1.
  const hangingQueenFen = '4k3/8/8/3q4/8/8/8/3RK3 b - - 0 1';

  /// Missed opportunity: Black (previous move) errs with Kd7 and the
  /// engine's [variation] starts with White's best move.
  MoveContext omissionContext(String variation) => MoveContext(
    previousMove: GameMove(
      gameId: 'test',
      moveNumber: 1,
      halfMove: 1,
      san: 'Kd7',
      fenBefore: hangingQueenFen,
    ),
    move: GameMove(
      gameId: 'test',
      moveNumber: 2,
      halfMove: 0,
      san: 'Rd2',
      variation: variation,
    ),
    config: const ClassificationConfig(),
  );

  MoveTag classifyOmission(String variation) => classifyMaterialLoss(
    omissionContext(variation),
    origin: MoveTag.originOpponentErrorMissed,
  );

  group('missed opportunity (material from the variation)', () {
    test('hanging piece taken on the first reply → lossInOneMove', () {
      expect(classifyOmission('Rxd5+'), MoveTag.lossInOneMove);
    });

    test('capture after a quiet move → lossInTwoMoves', () {
      expect(classifyOmission('Ke2 Ke7 Rxd5'), MoveTag.lossInTwoMoves);
    });

    test('no material won in the variation → lossNone', () {
      expect(classifyOmission('Ke2'), MoveTag.lossNone);
    });

    test('variation that cannot be replayed → lossUndetermined', () {
      expect(classifyOmission('Zz9'), MoveTag.lossUndetermined);
    });
  });
  group('_classify', () {
    test('lossNone when there is no material change', () {
      expect(_classify(_moveContext(halfMove: 0)), MoveTag.lossNone);
    });

    test('lossNone when the opponent never captures significant material', () {
      final move = _moveContext(halfMove: 0, materialAfter4: 0);
      expect(_classify(move), MoveTag.lossNone);
    });

    test('lossUndetermined when the material data is missing', () {
      final move = _moveContext(halfMove: 0, materialBefore: null);
      expect(_classify(move), MoveTag.lossUndetermined);
    });

    group('depth 1 - opponent captures on their first reply', () {
      test('white: loss not recovered → lossInOneMove', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter2: -300,
          materialAfter3: -300,
        );
        expect(_classify(move), MoveTag.lossInOneMove);
      });

      test('white: loss recovered immediately (an exchange) → lossNone', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter2: -300,
          materialAfter3: 0,
        );
        expect(_classify(move), MoveTag.lossNone);
      });

      test('white: game ends right after the capture → lossInOneMove', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter2: -500,
          materialAfter3: null,
        );
        expect(_classify(move), MoveTag.lossInOneMove);
      });

      test('white: loss below the 200 cp threshold → lossNone', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter2: -100,
          materialAfter3: -100,
        );
        expect(_classify(move), MoveTag.lossNone);
      });

      test('white: protected pawn captured, rook lost → lossInOneMove', () {
        final move = _moveContext(
          halfMove: 0,
          materialBefore: 100,
          materialAfter: 200,
          materialAfter2: -300,
          materialAfter3: -300,
        );
        expect(_classify(move), MoveTag.lossInOneMove);
      });

      test('black: loss not recovered → lossInOneMove', () {
        // For Black the loss is positive from White's perspective.
        final move = _moveContext(
          halfMove: 1,
          materialAfter2: 300,
          materialAfter3: 300,
        );
        expect(_classify(move), MoveTag.lossInOneMove);
      });

      test('black: loss recovered → lossNone', () {
        final move = _moveContext(
          halfMove: 1,
          materialAfter2: 300,
          materialAfter3: 0,
        );
        expect(_classify(move), MoveTag.lossNone);
      });
    });

    group('depth 2 - opponent captures on their second move', () {
      test('white: loss not recovered → lossInTwoMoves', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter4: -300,
          materialAfter5: -300,
        );
        expect(_classify(move), MoveTag.lossInTwoMoves);
      });

      test('white: loss recovered → lossNone', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter4: -300,
          materialAfter5: 0,
        );
        expect(_classify(move), MoveTag.lossNone);
      });

      test('white: game ends after the capture → lossInTwoMoves', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter4: -300,
          materialAfter5: null,
        );
        expect(_classify(move), MoveTag.lossInTwoMoves);
      });

      test('depth 1 takes precedence over depth 2', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter2: -300,
          materialAfter3: -300,
          materialAfter4: -600,
          materialAfter5: -600,
        );
        expect(_classify(move), MoveTag.lossInOneMove);
      });
    });

    group('depth 3 - opponent captures on their third move', () {
      test('white: loss not recovered → lossInThreeMoves', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter6: -300,
          materialAfter7: -300,
        );
        expect(_classify(move), MoveTag.lossInThreeMoves);
      });

      test('white: loss recovered → lossNone', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter6: -300,
          materialAfter7: 0,
        );
        expect(_classify(move), MoveTag.lossNone);
      });

      test('white: game ends after the capture → lossInThreeMoves', () {
        final move = _moveContext(
          halfMove: 0,
          materialAfter6: -300,
          materialAfter7: null,
        );
        expect(_classify(move), MoveTag.lossInThreeMoves);
      });
    });
  });
}
