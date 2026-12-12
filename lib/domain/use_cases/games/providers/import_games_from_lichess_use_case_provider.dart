import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/data/repositories/lichess_api_repository_provider.dart';
import 'package:chess_prove/domain/use_cases/games/providers/detect_blunders_use_case_provider.dart';
import 'package:chess_prove/domain/use_cases/games/import_games_from_lichess_use_case.dart';
import 'package:chess_prove/domain/use_cases/games/providers/import_opening_move_stats_use_case_provider.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'import_games_from_lichess_use_case_provider.g.dart';

@riverpod
ImportGamesFromLichessUseCase importGamesFromLichessUseCase(Ref ref) {
  return ImportGamesFromLichessUseCase(
    apiRepo: ref.watch(lichessApiRepositoryProvider),
    databaseRepo: ref.watch(databaseRepositoryProvider),

    detectBlundersUseCase: ref.watch(detectBlundersUseCaseProvider),
    importOpeningMoveStatsUseCase: ref.watch(
      importOpeningMoveStatsUseCaseProvider,
    ),
  );
}
