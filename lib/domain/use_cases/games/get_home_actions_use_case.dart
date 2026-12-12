// domain/use_cases/games/get_home_actions_use_case.dart

import 'package:chess_prove/domain/entities/home_action.dart';
import 'package:chess_prove/domain/entities/home_message.dart';
import 'package:chess_prove/domain/entities/home_target.dart';
import 'package:chess_prove/domain/repositories/game_stats_repository.dart';
import 'package:chess_prove/domain/use_cases/errors/build_training_suggestions.dart';
import 'package:chess_prove/domain/use_cases/games/import_games_params.dart';

/// Builds the ordered list of actions shown on the home screen.
///
/// Without games the only useful action is importing them. Otherwise the
/// training suggestions come first, already ordered by priority. The
/// greeting always comes first, so the list is never empty.
class GetHomeActionsUseCase {
  final GameStatsRepository gameStats;
  final BuildTrainingSuggestions trainingSuggestions;

  GetHomeActionsUseCase({
    required this.gameStats,
    required this.trainingSuggestions,
  });

  Future<List<HomeAction>> call() async {
    const welcome = HomeAction(WelcomeMessage());

    if (await gameStats.totalGames() == 0) {
      return const [
        welcome,
        HomeAction(NoGamesMessage(), ImportGamesTarget(ImportMode.newer)),
      ];
    }
    return [welcome, ...await trainingSuggestions()];
  }
}
