// data/datasources/local/daos/game_stats_dao.dart
//
// Data Access Object responsible for all statistics-related SQL queries.
//
// ## Design principles
//
// - Every public method issues a single SQL query (or at most a small fixed
//   number of them).  No in-memory aggregation is performed here; all GROUP
//   BY, COUNT, and SUM operations are delegated to SQLite.
//
// - Return types are plain Dart primitives or simple value records — never
//   Drift-generated DTO classes.  This keeps the DAO's public surface free of
//   generated-code types so the use case can map directly to domain entities
//   without an extra mapper layer.
//
// - Methods are intentionally stateless (no caching).  The stats screen calls
//   them once at load time; reactivity is not required.
//
// ## Table dependencies
//
// The DAO accesses four tables:
//   • Games              — for game-level counts, results, aliases, dates
//   • GameAnnotations    — for reviewed/favorite flags and userIsWhite
//   • GameMoves          — for blunder/opportunity move rows
//   • GameMoveAnnotations— for isBlunder, isLostOpportunity, isHangingPieceIn,
//                          reviewed flags on individual moves

import 'package:drift/drift.dart';

import '../database/database.dart';
import '../tables/game_annotations.dart';
import '../tables/game_move_annotations.dart';
import '../tables/game_moves.dart';
import '../tables/games.dart';

part 'game_stats_dao.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Raw result records  (private — not exported)
// ─────────────────────────────────────────────────────────────────────────────

/// Raw row returned by [GameStatsDao.aliasCountsRaw].
///
/// Holds the username and the number of games stored under that alias.
/// The use case converts this into [AliasStats] domain objects.
typedef AliasRow = ({String username, int count});

/// Raw row returned by [GameStatsDao.blunderBreakdownRaw].
///
/// [hangingCategory] maps to the isHangingPieceIn column value:
///   0  → other (piece was not left hanging, or field is null)
///   1  → hanging captured in 1 move
///   2  → hanging captured in 2 moves
///   3  → hanging captured in 3 moves
typedef BlunderRow = ({int hangingCategory, int count, int reviewedCount});

/// Raw row returned by [GameStatsDao.weeklySnapshotsRaw].
///
/// [weekMs] is the Unix epoch millisecond of the Monday of that ISO week.
/// Result and blunder counts are split by category so the use case can
/// assemble [WeeklySnapshot] objects without further queries.
typedef WeeklyRow = ({
  int weekMs,
  int totalGames,
  int wins,
  int draws,
  int losses,
  int totalBlunders,
  int hanging1,
  int hanging2,
  int hanging3,
  int otherBlunders,

  int opportunities,
});

/// Raw row returned by [GameStatsDao.colorStatsRaw].
///
/// [userIsWhite] drives the color split; [winner] is the raw Lichess winner
/// field ("white", "black", or null for draws).
typedef ColorRow = ({
  bool userIsWhite,
  int games,
  int wins,
  int draws,
  int losses,
  int blunders,
  int opportunities,
});

// ─────────────────────────────────────────────────────────────────────────────
// DAO
// ─────────────────────────────────────────────────────────────────────────────

/// Provides pre-aggregated statistics about the locally stored games.
///
/// All methods are intended to be called once per stats-screen load.
/// They do NOT expose reactive streams — use [GamesDao.watchGamesWithAnnotations]
/// if you need live updates.
@DriftAccessor(tables: [Games, GameAnnotations, GameMoves, GameMoveAnnotations])
class GameStatsDao extends DatabaseAccessor<AppDatabase>
    with _$GameStatsDaoMixin {
  GameStatsDao(super.db);

  // ── Global game counts ────────────────────────────────────────────────────

  /// Returns the total number of games stored locally.
  Future<int> totalGames() async {
    // Generates `SELECT COUNT(games.id) FROM games`.
    final query = selectOnly(games)..addColumns([games.id.count()]);
    final row = await query.getSingle();
    return row.read(games.id.count()) ?? 0;
  }

  /// Returns the number of games that have been marked as reviewed.
  ///
  /// A game is reviewed when [GameAnnotations.reviewed] is true.
  Future<int> reviewedGames() async {
    final query = selectOnly(gameAnnotations)
      ..addColumns([gameAnnotations.gameId.count()])
      ..where(gameAnnotations.reviewed.equals(true));
    final row = await query.getSingle();
    return row.read(gameAnnotations.gameId.count()) ?? 0;
  }

  /// Returns the number of games marked as favorite.
  Future<int> favoriteGames() async {
    final query = selectOnly(gameAnnotations)
      ..addColumns([gameAnnotations.gameId.count()])
      ..where(gameAnnotations.favorite.equals(true));
    final row = await query.getSingle();
    return row.read(gameAnnotations.gameId.count()) ?? 0;
  }

  // ── Global result counts ──────────────────────────────────────────────────

  /// Returns total wins, draws, and losses across all games and aliases.
  ///
  /// Joins [games] with [gameAnnotations] only (no move tables) so each game
  /// contributes exactly one row to the aggregation.  Games without an
  /// annotation row are counted as draws (winner IS NULL) with unknown color.
  ///
  /// Returns a record `(wins, draws, losses)`.
  Future<({int wins, int draws, int losses})> globalResults() async {
    final result = await customSelect(
      '''
      SELECT
        SUM(CASE
          WHEN ga.user_is_white = 1 AND g.winner = 'white' THEN 1
          WHEN ga.user_is_white = 0 AND g.winner = 'black' THEN 1
          ELSE 0
        END) AS wins,
        SUM(CASE WHEN g.winner IS NULL THEN 1 ELSE 0 END) AS draws,
        SUM(CASE
          WHEN ga.user_is_white = 1 AND g.winner = 'black' THEN 1
          WHEN ga.user_is_white = 0 AND g.winner = 'white' THEN 1
          ELSE 0
        END) AS losses
      FROM games g
      LEFT JOIN game_annotations ga ON ga.game_id = g.id
      ''',
      readsFrom: {games, gameAnnotations},
    ).getSingle();

    return (
      wins: (result.data['wins'] ?? 0) as int,
      draws: (result.data['draws'] ?? 0) as int,
      losses: (result.data['losses'] ?? 0) as int,
    );
  }

  // ── Alias breakdown ───────────────────────────────────────────────────────

  /// Returns the number of games stored per Lichess username (alias).
  ///
  /// A username appears in a game either as the white player or the black
  /// player.  We UNION both sides and count per username.
  ///
  /// The list is ordered by count descending so the most-played alias appears
  /// first in the UI.
  Future<List<AliasRow>> aliasCountsRaw() async {
    final rows = await customSelect(
      '''
      SELECT username, COUNT(*) AS cnt
      FROM (
        SELECT white_name AS username FROM games
        UNION ALL
        SELECT black_name AS username FROM games
      )
      GROUP BY username
      ORDER BY cnt DESC
      ''',
      readsFrom: {games},
    ).get();

    return rows
        .map(
          (r) => (
            username: r.read<String>('username'),
            count: (r.data['cnt'] ?? 0) as int,
          ),
        )
        .toList();
  }

  // ── Blunder breakdown ─────────────────────────────────────────────────────

  /// Returns blunder counts grouped by hanging-piece category.
  ///
  /// The [hangingCategory] in each row maps as follows:
  ///   0 → isHangingPieceIn IS NULL or 0  (non-hanging blunder)
  ///   1 → isHangingPieceIn = 1
  ///   2 → isHangingPieceIn = 2
  ///   3 → isHangingPieceIn = 3
  ///
  /// [reviewedCount] within each group is the number of those blunders
  /// that the user has already reviewed.
  Future<List<BlunderRow>> blunderBreakdownRaw() async {
    final rows = await customSelect(
      '''
      SELECT
        COALESCE(gma.is_hanging_piece_in, 0) AS hanging_category,
        COUNT(*)                              AS cnt,
        SUM(CASE WHEN gma.reviewed = 1 THEN 1 ELSE 0 END) AS reviewed_cnt
      FROM game_move_annotations gma
      WHERE gma.is_blunder = 1
      GROUP BY hanging_category
      ''',
      readsFrom: {gameMoveAnnotations},
    ).get();

    return rows
        .map(
          (r) => (
            hangingCategory: r.read<int>('hanging_category'),
            count: r.read<int>('cnt'),
            reviewedCount: r.read<int>('reviewed_cnt'),
          ),
        )
        .toList();
  }

  /// Returns the total number of missed opportunities (isLostOpportunity = 1).
  Future<({int total, int reviewed})> opportunityCountsRaw() async {
    final result = await customSelect(
      '''
      SELECT
        COUNT(*) AS total,
        SUM(CASE WHEN reviewed = 1 THEN 1 ELSE 0 END) AS reviewed_cnt
      FROM game_move_annotations
      WHERE is_lost_opportunity = 1
      ''',
      readsFrom: {gameMoveAnnotations},
    ).getSingle();

    return (
      total: (result.data['total'] ?? 0) as int,
      reviewed: (result.data['reviewed_cnt'] ?? 0) as int,
    );
  }

  // ── By-color breakdown ───────────────────────────────────────────────────

  /// Returns win/draw/loss and error counts split by the color the user
  /// played (derived from [GameAnnotations.userIsWhite]).
  ///
  /// Uses two CTEs (same pattern as [weeklySnapshotsRaw]) to keep game-level
  /// result aggregation separate from move-level blunder aggregation, avoiding
  /// the fan-out that a direct JOIN would cause.
  Future<List<ColorRow>> colorStatsRaw() async {
    final rows = await customSelect(
      '''
      WITH game_results AS (
        SELECT
          g.id        AS game_id,
          ga.user_is_white,
          CASE
            WHEN ga.user_is_white = 1 AND g.winner = 'white' THEN 1
            WHEN ga.user_is_white = 0 AND g.winner = 'black' THEN 1
            ELSE 0
          END AS is_win,
          CASE WHEN g.winner IS NULL THEN 1 ELSE 0 END AS is_draw,
          CASE
            WHEN ga.user_is_white = 1 AND g.winner = 'black' THEN 1
            WHEN ga.user_is_white = 0 AND g.winner = 'white' THEN 1
            ELSE 0
          END AS is_loss
        FROM games g
        JOIN game_annotations ga ON ga.game_id = g.id
      ),
      game_errors AS (
        SELECT
          gma.game_id,
          SUM(CASE WHEN gma.is_blunder = 1          THEN 1 ELSE 0 END) AS blunders,
          SUM(CASE WHEN gma.is_lost_opportunity = 1 THEN 1 ELSE 0 END) AS opportunities
        FROM game_move_annotations gma
        GROUP BY gma.game_id
      )
      SELECT
        gr.user_is_white,
        COUNT(*)               AS games,
        SUM(gr.is_win)         AS wins,
        SUM(gr.is_draw)        AS draws,
        SUM(gr.is_loss)        AS losses,
        COALESCE(SUM(ge.blunders),      0) AS blunders,
        COALESCE(SUM(ge.opportunities), 0) AS opportunities
      FROM game_results gr
      LEFT JOIN game_errors ge ON ge.game_id = gr.game_id
      GROUP BY gr.user_is_white
      ''',
      readsFrom: {games, gameAnnotations, gameMoveAnnotations},
    ).get();

    return rows
        .map(
          (r) => (
            userIsWhite: r.read<bool>('user_is_white'),
            games: (r.data['games'] ?? 0) as int,
            wins: (r.data['wins'] ?? 0) as int,
            draws: (r.data['draws'] ?? 0) as int,
            losses: (r.data['losses'] ?? 0) as int,
            blunders: (r.data['blunders'] ?? 0) as int,
            opportunities: (r.data['opportunities'] ?? 0) as int,
          ),
        )
        .toList();
  }

  // ── Weekly trend snapshots ────────────────────────────────────────────────

  /// Returns one row per ISO calendar week within the given date range
  /// (both bounds inclusive, expressed as Unix milliseconds).
  ///
  /// ## Design
  ///
  /// Two separate subqueries are combined with a LEFT JOIN on [week_ms] to
  /// avoid the fan-out problem: joining games directly with game_move_annotations
  /// produces one row per annotated move, which inflates SUM aggregates for
  /// wins/draws/losses by a factor equal to the number of annotated moves per
  /// game.  By keeping game-level aggregation (results) and move-level
  /// aggregation (blunders) in separate CTEs, each table is scanned once and
  /// the results are combined safely.
  ///
  /// ## Week truncation
  ///
  /// SQLite has no native ISO-week function.  We truncate to the UTC day by
  /// dividing [created_at] (milliseconds) by 86 400 000, then re-multiply to
  /// get the midnight-UTC millisecond of that day.  We then subtract the
  /// day-of-week offset (0=Sun…6=Sat, shifted so Mon=0) to land on the
  /// preceding Monday.  Using integer day arithmetic avoids the `strftime`
  /// locale/timezone issues observed on some Android SQLite builds.
  ///
  ///   day_number  = created_at / 86400000          (integer division → UTC day)
  ///   dow         = (day_number + 3) % 7            (0=Mon … 6=Sun, epoch=Thu)
  ///   monday_day  = day_number - dow
  ///   monday_ms   = monday_day * 86400000
  ///
  /// The epoch (1970-01-01) was a Thursday, so adding 3 before mod 7 shifts
  /// the cycle so that 0 = Monday.
  Future<List<WeeklyRow>> weeklySnapshotsRaw({
    required int fromMs,
    required int toMs,
  }) async {
    // ── Query 1: results by week (only the games + game_annotations tables) ──

    final gameRows = await customSelect(
      '''
    SELECT
      (created_at / 86400000 - (created_at / 86400000 + 3) % 7) * 86400000 AS week_ms,
      id AS game_id,
      CASE
        WHEN ga.user_is_white = 1 AND g.winner = 'white' THEN 1
        WHEN ga.user_is_white = 0 AND g.winner = 'black' THEN 1
        ELSE 0
      END AS is_win,
      CASE WHEN g.winner IS NULL THEN 1 ELSE 0 END AS is_draw,
      CASE
        WHEN ga.user_is_white = 1 AND g.winner = 'black' THEN 1
        WHEN ga.user_is_white = 0 AND g.winner = 'white' THEN 1
        ELSE 0
      END AS is_loss
    FROM games g
    LEFT JOIN game_annotations ga ON ga.game_id = g.id
    WHERE g.created_at BETWEEN ? AND ?
    ''',
      variables: [Variable.withInt(fromMs), Variable.withInt(toMs)],
      readsFrom: {games, gameAnnotations},
    ).get();

    if (gameRows.isEmpty) return [];

    // Build a map weekMs → game data (in Dart, without complex SQL)
    final weekMap =
        <
          int,
          ({
            int totalGames,
            int wins,
            int draws,
            int losses,
            List<String> gameIds,
          })
        >{};

    for (final r in gameRows) {
      final weekMs = (r.data['week_ms'] ?? 0) as int;
      final gameId = r.data['game_id'] as String;
      final isWin = (r.data['is_win'] ?? 0) as int;
      final isDraw = (r.data['is_draw'] ?? 0) as int;
      final isLoss = (r.data['is_loss'] ?? 0) as int;

      final existing = weekMap[weekMs];
      if (existing == null) {
        weekMap[weekMs] = (
          totalGames: 1,
          wins: isWin,
          draws: isDraw,
          losses: isLoss,
          gameIds: [gameId],
        );
      } else {
        weekMap[weekMs] = (
          totalGames: existing.totalGames + 1,
          wins: existing.wins + isWin,
          draws: existing.draws + isDraw,
          losses: existing.losses + isLoss,
          gameIds: [...existing.gameIds, gameId],
        );
      }
    }

    // ── Query 2: errors per game (only game_move_annotations) ──────────
    // A single query for all games in the range.
    final allGameIds = gameRows
        .map((r) => r.data['game_id'] as String)
        .toSet()
        .toList();

    // Drift doesn't support variable lists in IN, so we use manual placeholders.
    final placeholders = List.filled(allGameIds.length, '?').join(', ');
    final errorRows = await customSelect(
      '''
    SELECT
      game_id,
      SUM(CASE WHEN is_blunder = 1 THEN 1 ELSE 0 END) AS total_blunders,
      SUM(CASE WHEN is_blunder = 1 AND is_hanging_piece_in = 1 THEN 1 ELSE 0 END) AS hanging1,
      SUM(CASE WHEN is_blunder = 1 AND is_hanging_piece_in = 2 THEN 1 ELSE 0 END) AS hanging2,
      SUM(CASE WHEN is_blunder = 1 AND is_hanging_piece_in = 3 THEN 1 ELSE 0 END) AS hanging3,
      SUM(CASE WHEN is_blunder = 1
               AND (is_hanging_piece_in IS NULL OR is_hanging_piece_in = 0)
               THEN 1 ELSE 0 END) AS other_blunders,
      SUM(CASE WHEN is_lost_opportunity = 1 THEN 1 ELSE 0 END) AS opportunities
    FROM game_move_annotations
    WHERE game_id IN ($placeholders)
    GROUP BY game_id
    ''',
      variables: allGameIds.map(Variable.withString).toList(),
      readsFrom: {gameMoveAnnotations},
    ).get();

    // Map gameId → errors
    final errorMap =
        <
          String,
          ({
            int totalBlunders,
            int hanging1,
            int hanging2,
            int hanging3,
            int otherBlunders,
            int opportunities,
          })
        >{};
    for (final r in errorRows) {
      final gameId = r.data['game_id'] as String;
      errorMap[gameId] = (
        totalBlunders: (r.data['total_blunders'] ?? 0) as int,
        hanging1: (r.data['hanging1'] ?? 0) as int,
        hanging2: (r.data['hanging2'] ?? 0) as int,
        hanging3: (r.data['hanging3'] ?? 0) as int,
        otherBlunders: (r.data['other_blunders'] ?? 0) as int,
        opportunities: (r.data['opportunities'] ?? 0) as int,
      );
    }

    // ── Combine into _WeeklyRow, one per week ─────────────────────────────
    final sortedWeeks = weekMap.keys.toList()..sort();

    return sortedWeeks.map((weekMs) {
      final week = weekMap[weekMs]!;
      int tb = 0, h1 = 0, h2 = 0, h3 = 0, ob = 0, opp = 0;
      for (final gameId in week.gameIds) {
        final e = errorMap[gameId];
        if (e != null) {
          tb += e.totalBlunders;
          h1 += e.hanging1;
          h2 += e.hanging2;
          h3 += e.hanging3;
          ob += e.otherBlunders;
          opp += e.opportunities;
        }
      }
      return (
        weekMs: weekMs,
        totalGames: week.totalGames,
        wins: week.wins,
        draws: week.draws,
        losses: week.losses,
        totalBlunders: tb,
        hanging1: h1,
        hanging2: h2,
        hanging3: h3,
        otherBlunders: ob,
        opportunities: opp,
      );
    }).toList();
  }

  /// Returns the earliest and latest [Game.createdAt] timestamps stored in
  /// the database (Unix milliseconds).
  ///
  /// Used by the use case to determine the full date range for the chart
  /// before the user selects a window.
  Future<({int minMs, int maxMs})?> dateRange() async {
    final result = await customSelect(
      'SELECT MIN(created_at) AS min_ms, MAX(created_at) AS max_ms FROM games',
      readsFrom: {games},
    ).getSingleOrNull();

    if (result == null) return null;
    final min = result.read<int?>('min_ms');
    final max = result.read<int?>('max_ms');
    if (min == null || max == null) return null;
    return (minMs: min, maxMs: max);
  }
}
