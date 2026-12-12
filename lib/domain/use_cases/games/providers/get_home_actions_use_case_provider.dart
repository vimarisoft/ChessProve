import 'package:chess_prove/data/repositories/game_stats_repository_provider.dart';
import 'package:chess_prove/domain/use_cases/errors/providers/build_training_suggestions_provider.dart';
import 'package:chess_prove/domain/use_cases/games/get_home_actions_use_case.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'get_home_actions_use_case_provider.g.dart';

@riverpod
GetHomeActionsUseCase getHomeActionsUseCase(Ref ref) {
  return GetHomeActionsUseCase(
    gameStats: ref.watch(gameStatsRepositoryProvider),
    trainingSuggestions: ref.watch(buildTrainingSuggestionsProvider),
  );
}
