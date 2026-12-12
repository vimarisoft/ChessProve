// domain/use_cases/games/get_game_stats_use_case.dart
//
// Assembles a fully populated [GameStats] from the data provided by
// [GameStatsRepository].
//
// ## Responsibilities
//
// 1. Check for an empty database and short-circuit with [GameStats.empty()].
// 2. Fire all independent repository calls in parallel with [Future.wait].
// 3. Assemble the final [GameStats] aggregate from the results.
//
// ## What this use case does NOT do
//
// - It does not perform SQL or know anything about DAOs or database types.
// - It does not map raw records to domain entities — that is [GameStatsRepositoryImpl]'s job.
// - It does not cache — caching is [gameStatsProvider]'s responsibility.
//
// ## Layer compliance
//
// This class lives in the domain layer and depends only on:
//   • [GameStatsRepository]  — a domain-layer interface
//   • [GameStats] and its sub-entities — domain-layer entities
// No data-layer imports are allowed here.

import 'package:chess_prove/domain/entities/game_stats.dart';
import 'package:chess_prove/domain/repositories/game_stats_repository.dart';

/// Fetches and assembles a [GameStats] aggregate for the stats screen.
///
/// Instantiated and injected by [getGameStatsUseCaseProvider].
class GetGameStatsUseCase {
  const GetGameStatsUseCase(this._repository);

  final GameStatsRepository _repository;

  /// Fetches all required data and assembles a [GameStats].
  ///
  /// Independent calls are issued in parallel via [Future.wait] to keep
  /// total wall-clock time close to the slowest single query.
  ///
  /// Returns [GameStats.empty()] when no games are stored locally.
  Future<GameStats> call() async {
    // Short-circuit: no games → return sentinel immediately.
    final total = await _repository.totalGames();
    if (total == 0) return GameStats.empty();

    // Fetch the date range first so we can pass it to weeklySnapshots.
    final range = await _repository.dateRange();

    // Fire all remaining queries in parallel.
    final results = await Future.wait([
      _repository.reviewedGames(), // [0] int
      _repository.favoriteGames(), // [1] int
      _repository.globalResults(), // [2] ({wins, draws, losses})
      _repository.aliasCounts(total), // [3] List<AliasStats>

      _repository.colorStats(), // [4] ColorStats
      if (range != null)
        _repository.weeklySnapshots(
          fromMs: range.minMs,
          toMs: range.maxMs,
        ), // [5] List<WeeklySnapshot> (only if range exists)
    ]);

    final reviewed = results[0] as int;
    final favorites = results[1] as int;
    final globalRes = results[2] as ({int wins, int draws, int losses});
    final aliases = results[3] as List<AliasStats>;

    final colors = results[4] as ColorStats;
    final snapshots = range != null
        ? results[5] as List<WeeklySnapshot>
        : <WeeklySnapshot>[];

    return GameStats(
      totalGames: total,
      reviewedGames: reviewed,
      favoriteGames: favorites,
      totalWins: globalRes.wins,
      totalDraws: globalRes.draws,
      totalLosses: globalRes.losses,
      aliasStats: aliases,

      colorStats: colors,
      weeklySnapshots: snapshots,
    );
  }
}
