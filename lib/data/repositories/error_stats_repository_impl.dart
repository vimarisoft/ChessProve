// data/repositories/error_stats_repository_impl.dart
//
// Maps `GameErrorStatsDao` raw records (DTOs) to the `ErrorStats` domain
// entity and composes the per-category results in a single call. Keeping the
// mapping here means the domain layer never imports data-layer types and the
// DAO never imports domain entities (other than the persisted `MoveTag`
// enum).

import 'package:chess_prove/data/datasources/local/daos/game_error_stats_dao.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/error_stats.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/domain/repositories/error_stats_repository.dart';

class ErrorStatsRepositoryImpl implements ErrorStatsRepository {
  const ErrorStatsRepositoryImpl(this._dao);

  final GameErrorStatsDao _dao;

  /// Categories aggregated by [errorStats]. `origin` is included on purpose:
  /// it is where "own blunder" vs "missed opportunity" splits live. Keep the
  /// list here so the screen does not need to know which categories the data
  /// layer covers.
  static const List<MoveTagCategory> _categories = [
    MoveTagCategory.origin,
    MoveTagCategory.materialLoss,
    MoveTagCategory.advantage,
    MoveTagCategory.clockSituation,
    MoveTagCategory.thinkTime,
    MoveTagCategory.endgameType,
    MoveTagCategory.tacticalTheme,
  ];
  @override
  Future<ErrorStats> errorStats(BlunderCommonCriteria criteria) async {
    final overview = await _dao.overview(criteria);
    final totalGames = await _dao.gameCount(criteria);

    final categoryStats = <MoveTagCategory, List<TagCount>>{};
    for (final category in _categories) {
      final rows = await _dao.tagCounts(criteria, category: category);
      categoryStats[category] = [
        for (final r in rows) TagCount(tag: r.tag, moves: r.moves),
      ];
    }

    // Break the "empty vs non-empty" branch out of the ternary: mixing
    // `List<WeeklyErrorCount>` with `List<({int weekMs, int errors})>` in a
    // single expression widens the inferred type to `List<Object>`, which
    // erases the record fields. Explicit if/else keeps `r.weekMs` / `r.errors`
    // accessible.
    List<WeeklyErrorCount> weeklyTrend;
    if (overview.total == 0) {
      weeklyTrend = const [];
    } else {
      final now = DateTime.now();
      // 10 years back covers any realistic local DB and avoids a second
      // query for MIN(created_at).
      final fromMs = DateTime(now.year - 10).millisecondsSinceEpoch;
      final toMs = now.millisecondsSinceEpoch;

      final errorsByWeek = {
        for (final r in await _dao.weeklyTrend(
          criteria: criteria,
          fromMs: fromMs,
          toMs: toMs,
        ))
          r.weekMs: r.errors,
      };
      // Weeks come from the games query, so a week with games but no
      // matching errors shows up as 0 instead of disappearing.
      final rawGames = await _dao.weeklyGames(
        criteria: criteria,
        fromMs: fromMs,
        toMs: toMs,
      );
      weeklyTrend = [
        for (final g in rawGames)
          WeeklyErrorCount(
            weekStart: DateTime.fromMillisecondsSinceEpoch(
              g.weekMs,
              isUtc: true,
            ),
            errors: errorsByWeek[g.weekMs] ?? 0,
            games: g.games,
          ),
      ];
    }

    return ErrorStats(
      totalErrors: overview.total,
      reviewedErrors: overview.reviewed,
      totalGames: totalGames,
      categoryStats: categoryStats,
      weeklyTrend: weeklyTrend,
    );
  }

  @override
  Future<TagStats> tagStats(BlunderCommonCriteria criteria) async {
    final overview = await _dao.overview(criteria);
    final rows = await _dao.tagCounts(criteria);
    return TagStats(
      totalErrors: overview.total,
      counts: {for (final r in rows) r.tag: r.moves},
    );
  }
}
