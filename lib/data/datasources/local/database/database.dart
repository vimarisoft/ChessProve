// data/datasources/local/database/database.dart

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:chess_prove/data/datasources/local/daos/fen_opening_info_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/game_error_stats_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/game_moves_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/game_stats_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/opening_improvement_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/opening_move_stats_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/opening_position_annotations_dao.dart';
import 'package:chess_prove/data/datasources/local/tables/fen_opening_infos.dart';
import 'package:chess_prove/data/datasources/local/tables/game_move_annotations.dart';
import 'package:chess_prove/data/datasources/local/tables/game_move_tags.dart';
import 'package:chess_prove/data/datasources/local/tables/game_moves.dart';
import 'package:chess_prove/data/datasources/local/tables/opening_move_stats.dart';
import 'package:chess_prove/data/datasources/local/tables/opening_position_annotations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io';
import 'package:chess_prove/domain/entities/move_tag.dart';

import '../tables/games.dart';
import '../tables/game_annotations.dart';
import '../daos/games_dao.dart';

part 'database.g.dart';

/// Central Drift database definition for the app.
///

@DriftDatabase(
  tables: [
    Games,
    GameAnnotations,
    GameMoves,
    GameMoveAnnotations,
    GameMoveTags,
    OpeningMoveStats,
    OpeningPositionAnnotations,
    FenOpeningInfos,
  ],
  daos: [
    GamesDao,
    GameMovesDao,
    OpeningMoveStatsDao,
    OpeningImprovementDao,
    OpeningPositionAnnotationsDao,
    FenOpeningInfoDao,
    GameStatsDao,
    GameErrorStatsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Test constructor: runs on the given [executor], e.g. an in-memory one.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    // Beta policy: any schema change wipes the local data and recreates
    // every table. Users re-import their games from Lichess.
    onUpgrade: (m, from, to) async {
      for (final table in allTables.toList().reversed) {
        await m.drop(table);
      }
      await m.createAll();
    },
  );

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'app_database.sqlite'));
      return NativeDatabase.createInBackground(file, logStatements: false);
    });
  }
}
