import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/data/repositories/lichess_api_repository_provider.dart';
import 'package:chess_prove/domain/use_cases/games/import_opening_move_stats_use_case.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'import_opening_move_stats_use_case_provider.g.dart';

@riverpod
ImportOpeningMoveStatsUseCase importOpeningMoveStatsUseCase(Ref ref) {
  return ImportOpeningMoveStatsUseCase(
    apiRepo: ref.watch(lichessApiRepositoryProvider),
    databaseRepo: ref.watch(databaseRepositoryProvider),
  );
}
