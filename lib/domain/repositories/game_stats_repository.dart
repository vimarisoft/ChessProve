// domain/repositories/game_stats_repository.dart
//
// Abstract boundary between the domain layer and the data layer for all
// statistics-related queries.
//
// ## Design rationale
//
// Keeping stats queries in a dedicated repository (rather than adding them to
// the general [DatabaseRepository]) has two benefits:
//
// 1. Single Responsibility — [DatabaseRepository] handles CRUD for games and
//    moves; [GameStatsRepository] handles read-only aggregation.
//
// 2. Testability — [GetGameStatsUseCase] depends only on this interface, so
//    tests can inject a trivial in-memory fake without touching SQLite.
//
// ## Return types
//
// All methods return domain entities ([AliasStats], [BlunderBreakdown], etc.)
// rather than raw DAO records.  The mapping from SQL rows to domain objects
// lives in [GameStatsRepositoryImpl], which is the correct place for it:
// the domain layer never imports data-layer types.

import 'package:chess_prove/domain/entities/game_stats.dart';

/// Read-only repository that provides pre-aggregated game statistics.
///
/// Implemented by [GameStatsRepositoryImpl].
/// Consumed exclusively by [GetGameStatsUseCase].
abstract class GameStatsRepository {
  // ── Scalar counts ─────────────────────────────────────────────────────────

  /// Total number of games stored in the local database.
  Future<int> totalGames();

  /// Number of games the user has marked as reviewed.
  Future<int> reviewedGames();

  /// Number of games the user has marked as favorite.
  Future<int> favoriteGames();

  // ── Global result breakdown ───────────────────────────────────────────────

  /// Win / draw / loss counts across all games and aliases.
  Future<({int wins, int draws, int losses})> globalResults();

  // ── Alias breakdown ───────────────────────────────────────────────────────

  /// Per-alias game counts as domain objects, sorted by count descending.
  ///
  /// [total] is passed in so the implementation can compute [AliasStats.percentage]
  /// without an extra query.
  Future<List<AliasStats>> aliasCounts(int total);

  // ── By-color breakdown ───────────────────────────────────────────────────

  /// Win / draw / loss and error rates split by the color the user played.
  Future<ColorStats> colorStats();

  // ── Trend data ────────────────────────────────────────────────────────────

  /// Weekly aggregates for the given date range (Unix milliseconds, inclusive).
  ///
  /// Results are ordered chronologically (oldest week first).
  Future<List<WeeklySnapshot>> weeklySnapshots({
    required int fromMs,
    required int toMs,
  });

  /// Earliest and latest [Game.createdAt] timestamps in the database.
  ///
  /// Returns null when the database is empty.
  Future<({int minMs, int maxMs})?> dateRange();
}
