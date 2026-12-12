import 'package:chess_prove/data/datasources/local/daos/fen_opening_info_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/game_error_stats_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/game_moves_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/game_stats_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/opening_improvement_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/opening_move_stats_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/opening_position_annotations_dao.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'database.dart';
import '../daos/games_dao.dart';

part 'database_provider.g.dart';

@Riverpod(keepAlive: true)
AppDatabase database(Ref ref) {
  return AppDatabase();
}

@riverpod
GamesDao gamesDao(Ref ref) {
  return ref.watch(databaseProvider).gamesDao;
}

@riverpod
OpeningMoveStatsDao openingMoveStatsDao(Ref ref) {
  return ref.watch(databaseProvider).openingMoveStatsDao;
}

@riverpod
OpeningImprovementDao openingImprovementDao(Ref ref) {
  return ref.watch(databaseProvider).openingImprovementDao;
}

@riverpod
GameMovesDao gameMovesDao(Ref ref) => ref.watch(databaseProvider).gameMovesDao;

@riverpod
OpeningPositionAnnotationsDao openingPositionAnnotationsDao(Ref ref) =>
    ref.watch(databaseProvider).openingPositionAnnotationsDao;
@riverpod
GameStatsDao gameStatsDao(Ref ref) => ref.watch(databaseProvider).gameStatsDao;

@riverpod
GameErrorStatsDao errorStatsDao(Ref ref) =>
    ref.watch(databaseProvider).gameErrorStatsDao;

@riverpod
FenOpeningInfoDao fenOpeningInfoDao(Ref ref) {
  return ref.watch(databaseProvider).fenOpeningInfoDao;
}
