// data/repositories/game_stats_repository_impl.dart
//
// Concrete implementation of [GameStatsRepository].
//
// ## Responsibilities
//
// - Call [GameStatsDao] methods to obtain raw SQL results.
// - Map raw records (plain Dart anonymous records) to typed domain entities.
// - Keep all data-layer concerns (DAO types, SQL column names, raw records)
//   strictly inside this file — nothing leaks into the domain layer.
//
// ## What this class does NOT do
//
// - It does not perform business logic.  Assembling [GameStats] from the
//   individual pieces is the job of [GetGameStatsUseCase].
// - It does not cache results.  Caching is the provider's responsibility.

import 'package:chess_prove/data/datasources/local/daos/game_stats_dao.dart';
import 'package:chess_prove/domain/entities/game_stats.dart';
import 'package:chess_prove/domain/repositories/game_stats_repository.dart';

/// SQLite-backed implementation of [GameStatsRepository].
///
/// Injected by [gameStatsRepositoryProvider] (see game_stats_repository_provider.dart).
class GameStatsRepositoryImpl implements GameStatsRepository {
  const GameStatsRepositoryImpl(this._dao);

  final GameStatsDao _dao;

  // ── Scalar counts ─────────────────────────────────────────────────────────

  @override
  Future<int> totalGames() => _dao.totalGames();

  @override
  Future<int> reviewedGames() => _dao.reviewedGames();

  @override
  Future<int> favoriteGames() => _dao.favoriteGames();

  // ── Global results ────────────────────────────────────────────────────────

  @override
  Future<({int wins, int draws, int losses})> globalResults() =>
      _dao.globalResults();

  // ── Alias breakdown ───────────────────────────────────────────────────────

  /// Maps raw alias rows to [AliasStats] domain objects.
  ///
  /// [total] is the total game count, used to compute [AliasStats.percentage]
  /// without an extra query.
  @override
  Future<List<AliasStats>> aliasCounts(int total) async {
    final rows = await _dao.aliasCountsRaw();
    return rows
        .map(
          (r) => AliasStats(
            username: r.username,
            gameCount: r.count,
            percentage: total == 0 ? 0.0 : r.count / total,
          ),
        )
        .toList();
  }

  // ── By-color breakdown ───────────────────────────────────────────────────

  /// Maps raw color rows to a single [ColorStats] domain object.
  ///
  /// The DAO returns at most two rows (one per color).  Missing colors
  /// default to zero when no games have been played with that color.
  @override
  Future<ColorStats> colorStats() async {
    final rows = await _dao.colorStatsRaw();

    ({
      int games,
      int wins,
      int draws,
      int losses,
      int blunders,
      int opportunities,
    }) white = (
          games: 0,
          wins: 0,
          draws: 0,
          losses: 0,
          blunders: 0,
          opportunities: 0,
        ),
        black = (
          games: 0,
          wins: 0,
          draws: 0,
          losses: 0,
          blunders: 0,
          opportunities: 0,
        );

    for (final r in rows) {
      final mapped = (
        games: r.games,
        wins: r.wins,
        draws: r.draws,
        losses: r.losses,
        blunders: r.blunders,
        opportunities: r.opportunities,
      );
      if (r.userIsWhite) {
        white = mapped;
      } else {
        black = mapped;
      }
    }

    return ColorStats(
      gamesAsWhite: white.games,
      gamesAsBlack: black.games,
      winsAsWhite: white.wins,
      drawsAsWhite: white.draws,
      lossesAsWhite: white.losses,
      winsAsBlack: black.wins,
      drawsAsBlack: black.draws,
      lossesAsBlack: black.losses,
    );
  }

  // ── Trend data ────────────────────────────────────────────────────────────

  /// Maps raw weekly rows to [WeeklySnapshot] domain objects.
  @override
  Future<List<WeeklySnapshot>> weeklySnapshots({
    required int fromMs,
    required int toMs,
  }) async {
    final rows = await _dao.weeklySnapshotsRaw(fromMs: fromMs, toMs: toMs);
    return rows
        .map(
          (r) => WeeklySnapshot(
            weekStart: DateTime.fromMillisecondsSinceEpoch(
              r.weekMs,
              isUtc: true,
            ),
            totalGames: r.totalGames,
            wins: r.wins,
            draws: r.draws,
            losses: r.losses,

            opportunities: r.opportunities,
          ),
        )
        .toList();
  }

  @override
  Future<({int minMs, int maxMs})?> dateRange() => _dao.dateRange();
}
