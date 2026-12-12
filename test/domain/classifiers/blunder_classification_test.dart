import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/data/repositories/lichess_api_repository_impl.dart';
import 'package:chess_prove/domain/classifiers/blunder_classifier.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/domain/services/enrich_game_moves.dart';

import 'test_helpers.dart';

// plus imports of Game, GameMove, MoveTag, parseMovesFromJson,
// enrichGameMoves and classifyGameBlunders

/// Runs the import + detection steps on a stored Lichess game, no database.
List<GameMove> _classify(String gameId, {required bool isUserWhite}) {
  final json =
      jsonDecode(File('test/fixtures/games/$gameId.json').readAsStringSync())
          as Map<String, dynamic>;
  final game = Game.fromJson(json);
  final moves = enrichGameMoves(game, parseMovesFromJson(json, game.id));
  return classifyGameBlunders(
    moves,
    isUserWhite: isUserWhite,
    clock: game.clock,
  );
}

void main() {
  group('blunders of real games', () {
    final cases = [
      (
        id: 'idS0',
        white: true,
        number: 14,
        half: 0,
        expected: {MoveTag.originOpponentErrorMissed, MoveTag.lossInThreeMoves},
      ),

      (
        id: 'idS1',
        white: true,
        number: 24,
        half: 0,
        expected: {
          MoveTag.originOwn,
          MoveTag.lossInOneMove,
          MoveTag.tacticalHangingPiece,
        },
      ),
    ];

    for (final c in cases) {
      test('${c.id} ${c.number}.${c.half}', () {
        // print(_classify(c.id, isUserWhite: c.white));
        final move = _classify(
          c.id,
          isUserWhite: c.white,
        ).firstWhere((m) => m.moveNumber == c.number && m.halfMove == c.half);
        expect(move.gameMoveAnnotation!.tags, containsAll(c.expected));
      });
    }
  });

  group('classifyBlunder', () {
    test('returns exactly one tag per category', () {
      final tags = classifyBlunder(
        testContext(
          testMove(5, evalBefore: 0, clockCentis: 30000),
          clock: blitzClock,
        ),
      );

      for (final category in MoveTagCategory.values) {
        expect(
          tags.where((t) => t.category == category),
          hasLength(1),
          reason: category.name,
        );
      }
    });
  });

  group('classifyGameBlunders', () {
    test('context: previous own move is two plies back', () {
      final moves = [
        testMove(1, clockCentis: 29000),
        testMove(2, clockCentis: 30000),
        testMove(3, clockCentis: 30000),
        testMove(4, clockCentis: 28000),
        testMove(
          5,
          clockCentis: 27300,
          judgmentName: 'Blunder',
          evalBefore: -40,
        ),
        testMove(6, clockCentis: 30000),
      ];

      final result = classifyGameBlunders(
        moves,
        isUserWhite: true,
        clock: blitzClock,
      );

      expect(result, hasLength(1));
      expect(
        result.single.gameMoveAnnotation!.tags,
        containsAll([
          MoveTag.thinkLong,
          MoveTag.clockComfortable,
          MoveTag.advantageEqual,
        ]),
      );
    });

    test('without clock the clock tags are unknown', () {
      final moves = [testMove(5, judgmentName: 'Blunder', evalBefore: 0)];

      final tags = classifyGameBlunders(
        moves,
        isUserWhite: true,
      ).single.gameMoveAnnotation!.tags;

      expect(tags, containsAll([MoveTag.clockUnknown, MoveTag.thinkUnknown]));
    });
  });
}
