import 'package:chess_prove/data/datasources/local/database/database_provider.dart';
import 'package:chess_prove/data/repositories/database_repository_impl.dart';
import 'package:chess_prove/data/repositories/lichess_api_repository_provider.dart';

import 'package:chess_prove/domain/repositories/database_repository.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part "database_repository_provider.g.dart";

@riverpod
DatabaseRepository databaseRepository(Ref ref) {
  return DatabaseRepositoryImpl(
    gamesDao: ref.read(gamesDaoProvider),
    gameMovesDao: ref.read(gameMovesDaoProvider),
    openingMoveStatsDao: ref.read(openingMoveStatsDaoProvider),
    openingImprovementDao: ref.read(openingImprovementDaoProvider),
    openingPositionAnnotationsDao: ref.read(
      openingPositionAnnotationsDaoProvider,
    ),
    fenOpeningInfoDao: ref.read(fenOpeningInfoDaoProvider),
    lichessApiRepository: ref.read(lichessApiRepositoryProvider),
    database: ref.watch(databaseProvider),
  );
}
