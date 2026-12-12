import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/data/datasources/local/database/database.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';

// Four games, two errors each (moves 10 and 20). Every game has its own tag
// so the tag counts reveal which games a window contains. g3 and g4 share
// `createdAt` to exercise the tie-break.
//
// Order, most recent first:
//   (g3,20) (g3,10) (g4,20) (g4,10) (g2,20) (g2,10) (g1,20) (g1,10)
void main() {
  late AppDatabase db;
  final tags = MoveTag.values.take(4).toList();
  final tagOf = {'g1': tags[0], 'g2': tags[1], 'g3': tags[2], 'g4': tags[3]};

  Future<void> insertGame(String id, int createdAt) async {
    await db
        .into(db.games)
        .insert(
          GamesCompanion.insert(
            id: id,
            rated: true,
            variant: 'standard',
            speed: 'blitz',
            perf: 'blitz',
            createdAt: createdAt,
            lastMoveAt: createdAt,
            status: 'mate',
            whiteRating: 1500,
            blackRating: 1500,
          ),
        );
    await db
        .into(db.gameAnnotations)
        .insert(
          GameAnnotationsCompanion.insert(
            gameId: id,
            userId: "-",
            userIsWhite: true,
          ),
        );
    for (final moveNumber in [10, 20]) {
      await db
          .into(db.gameMoves)
          .insert(
            GameMovesCompanion.insert(
              gameId: id,
              moveNumber: moveNumber,
              halfMove: 0,
              san: 'e4',
            ),
          );
      await db
          .into(db.gameMoveAnnotations)
          .insert(
            GameMoveAnnotationsCompanion.insert(
              gameId: id,
              moveNumber: moveNumber,
              halfMove: 0,
            ),
          );
      await db
          .into(db.gameMoveTags)
          .insert(
            GameMoveTagsCompanion.insert(
              gameId: id,
              moveNumber: moveNumber,
              halfMove: 0,
              tag: tagOf[id]!,
            ),
          );
    }
  }

  BlunderCommonCriteria windowed(int limit, int skip, {Set<MoveTag>? tags}) =>
      BlunderCommonCriteria(
        tags: tags ?? const {},
        window: (limit: limit, skip: skip),
      );

  Future<Map<MoveTag, int>> counts(BlunderCommonCriteria criteria) async {
    final rows = await db.gameErrorStatsDao.tagCounts(criteria);
    return {for (final r in rows) r.tag: r.moves};
  }

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await insertGame('g1', 1000);
    await insertGame('g2', 2000);
    await insertGame('g3', 3000);
    await insertGame('g4', 3000);
  });

  tearDown(() => db.close());

  test('without a window every error counts', () async {
    final dao = db.gameErrorStatsDao;
    expect((await dao.overview(const BlunderCommonCriteria())).total, 8);
  });

  test('consecutive windows split the errors without overlap', () async {
    final dao = db.gameErrorStatsDao;

    expect((await dao.overview(windowed(3, 0))).total, 3);
    expect(await counts(windowed(3, 0)), {tagOf['g3']!: 2, tagOf['g4']!: 1});

    expect((await dao.overview(windowed(3, 3))).total, 3);
    expect(await counts(windowed(3, 3)), {tagOf['g4']!: 1, tagOf['g2']!: 2});

    // Only two errors are left for the third slice.
    expect((await dao.overview(windowed(3, 6))).total, 2);
    expect(await counts(windowed(3, 6)), {tagOf['g1']!: 2});
  });

  test('the window is applied after the other filters', () async {
    final dao = db.gameErrorStatsDao;
    final onlyG1 = {tagOf['g1']!};

    expect((await dao.overview(BlunderCommonCriteria(tags: onlyG1))).total, 2);
    expect((await dao.overview(windowed(1, 0, tags: onlyG1))).total, 1);
  });

  test('a window past the end is empty', () async {
    final dao = db.gameErrorStatsDao;
    expect((await dao.overview(windowed(3, 20))).total, 0);
    expect(await counts(windowed(3, 20)), isEmpty);
  });
}
