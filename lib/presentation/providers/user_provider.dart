import 'package:chess_prove/data/repositories/game_stats_repository_provider.dart';
import 'package:chess_prove/domain/entities/game_stats.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'user_provider.g.dart';

@riverpod
Future<List<String>> userNames(Ref ref) async {
  final repository = ref.read(gameStatsRepositoryProvider);
  final total = await repository.totalGames();

  final List<AliasStats> statsList = await repository.aliasCounts(total);

  return statsList
      .where((stats) => stats.percentage > 0.1)
      .map((stats) => stats.username)
      .toList();
}
