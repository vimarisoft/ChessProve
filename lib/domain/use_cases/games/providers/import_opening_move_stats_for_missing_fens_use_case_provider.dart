import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/domain/use_cases/games/import_opening_move_stats_for_missing_fens_use_case.dart';
import 'package:chess_prove/domain/use_cases/games/providers/import_opening_move_stats_use_case_provider.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'import_opening_move_stats_for_missing_fens_use_case_provider.g.dart';

@riverpod
ImportOpeningMoveStatsForMissingFensUseCase
importOpeningMoveStatsForMissingFensUseCase(Ref ref) {
  return ImportOpeningMoveStatsForMissingFensUseCase(
    databaseRepo: ref.watch(databaseRepositoryProvider),

    importOpeningMoveStatsUseCase: ref.watch(
      importOpeningMoveStatsUseCaseProvider,
    ),
  );
}
