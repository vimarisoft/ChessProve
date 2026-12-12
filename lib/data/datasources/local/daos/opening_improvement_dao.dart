// data/datasources/local/daos/opening_improvement_dao.dart

import 'package:drift/drift.dart';
import 'package:chess_prove/data/datasources/local/database/database.dart';
import 'package:chess_prove/data/datasources/local/tables/fen_opening_infos.dart';
import 'package:chess_prove/data/datasources/local/tables/game_annotations.dart';
import 'package:chess_prove/data/datasources/local/tables/game_moves.dart';
import 'package:chess_prove/data/datasources/local/tables/opening_move_stats.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_constants.dart';

part 'opening_improvement_dao.g.dart';

/// Raw result row returned by [OpeningImprovementDao.getImprovementMoves].
///
/// ## ECO fields
///
/// The six nullable ECO fields are populated by a LEFT JOIN against
/// [FenOpeningInfos] in the query.  They are nullable because:
///   - The LEFT JOIN returns NULLs when no [FenOpeningInfo] row has been
///     computed yet for this FEN (e.g. first-run before import).
///   - Even when a row exists, the fields themselves may be null for
///     positions outside the standard ECO tree.
///
/// Mapping to the domain entity [OpeningImprovementMove] is handled by
/// [OpeningImprovementRowMapper] in `opening_improvement_move_mappers.dart`.
class OpeningImprovementRow {
  final String fenBefore;
  final String playedUci;
  final String playedSan;
  final int occurrences;
  final bool userIsWhite;

  // Stats of the played move (aggregated across all occurrences).
  final int playedWhite;
  final int playedDraws;
  final int playedBlack;

  final int globalWhite;
  final int globalDraws;
  final int globalBlack;
  final int averageRating;
  final String dateRetrieved;

  // Best available move at this position.
  final double bestWinPct;
  final String bestMoveUci;
  final String bestMoveSan;

  // ECO classification — nullable (LEFT JOIN against fen_opening_infos).
  final String? displayEco;
  final String? displayName;
  final String? ecoGroup;
  final String? ecoGroupName;
  final String? ecoSuperGroup;
  final String? ecoSuperGroupName;

  const OpeningImprovementRow({
    required this.fenBefore,
    required this.playedUci,
    required this.playedSan,
    required this.occurrences,
    required this.userIsWhite,
    required this.playedWhite,
    required this.playedDraws,
    required this.playedBlack,
    required this.globalWhite,
    required this.globalDraws,
    required this.globalBlack,
    required this.averageRating,
    required this.dateRetrieved,
    required this.bestWinPct,
    required this.bestMoveUci,
    required this.bestMoveSan,
    this.displayEco,
    this.displayName,
    this.ecoGroup,
    this.ecoGroupName,
    this.ecoSuperGroup,
    this.ecoSuperGroupName,
  });
}

/// DAO for the Opening Improvement screen.
///
/// ## Query structure
///
/// Uses UNION ALL of two CTEs (white_moves / black_moves) to avoid
/// SQLite's restriction on referencing outer-join columns inside scalar
/// subqueries.  Each CTE groups by (fen_before, move_uci) and computes:
///   - played_win_pct / best_win_pct / margin
///   - best_move_uci / best_move_san
///   - occurrences
///
/// ## ECO JOIN (v3)
///
/// Both CTEs now include a LEFT JOIN against [fen_opening_infos] on
/// `fen_before`.  The join is LEFT so that positions without a computed
/// [FenOpeningInfo] still appear in the results — the ECO columns are
/// simply null in that case.
///
/// The joined columns are: display_eco, display_name, eco_group,
/// eco_group_name, eco_super_group, eco_super_group_name.
@DriftAccessor(
  tables: [GameMoves, GameAnnotations, OpeningMoveStats, FenOpeningInfos],
)
class OpeningImprovementDao extends DatabaseAccessor<AppDatabase>
    with _$OpeningImprovementDaoMixin {
  OpeningImprovementDao(super.db);

  static const _pageSize = 30;

  /// Retrieves a paginated list of opening improvement opportunities for the user.
  ///
  /// An **opening improvement** is a position where:
  ///   - The user has played a specific move (recorded in [game_moves]) at least
  ///     once in a real game.
  ///   - That same position and move exist in the Lichess opening database
  ///     ([opening_move_stats]), providing statistical win percentages.
  ///   - There exists at least one alternative move in that same position with a
  ///     higher win percentage than the one the user played — i.e. a statistically
  ///     better option that the user overlooked or avoided.
  ///
  /// The "margin" column quantifies the improvement potential: it is the
  /// difference between the best available win percentage and the win percentage
  /// of the move the user actually played. A higher margin means a greater
  /// statistical incentive to switch to the suggested move.
  ///
  /// Rows are computed separately for positions where the user played as White
  /// (CTE [white_moves], half_move = 0) and as Black (CTE [black_moves],
  /// half_move = 1), then combined via UNION ALL. Win percentage is computed
  /// as white/(white+draws+black) for White, and black/(white+draws+black)
  /// for Black, consistently across played and best-move statistics.
  ///
  /// Each row in the result represents a unique (fen_before, played_move) pair
  /// and includes:
  ///   - The position FEN and the move the user played (SAN + UCI).
  ///   - The number of times the user has played that move ([occurrences]).
  ///   - Aggregated game counts from the opening database for the played move.
  ///   - The statistically best alternative move (SAN + UCI) and its win %.
  ///   - The margin (best win % − played win %).
  ///   - ECO classification of the position (may be NULL if not yet computed).
  ///
  /// Rows where no alternative move meets the [minFrequency] threshold are
  /// excluded (margin IS NOT NULL), ensuring suggestions are statistically
  /// meaningful.
  ///
  /// ## Parameters
  ///
  /// - [speed]                Unused at the moment; reserved for future filtering
  ///                          by time control.
  /// - [sortByOccurrences]    If `true`, results are sorted by [occurrences]
  ///                          descending first, then by [margin] descending.
  ///                          If `false`, results are sorted by [margin]
  ///                          descending first, then by [occurrences] descending.
  /// - [page]                 Zero‑based page number. Page size is fixed
  ///                          internally to 30 rows.
  /// - [ecoSuperGroup]        Filter by the super‑group (broad category) of the
  ///                          ECO classification, e.g. `"Open openings"`.
  ///                          Pass empty string to disable this filter.
  /// - [ecoGroup]             Filter by the ECO group (opening family), e.g.
  ///                          `"Sicilian Defence"`. Pass empty string to disable.
  /// - [minFrequency]         Minimum total number of games (white + draws + black)
  ///                          that a move must have in the opening database to be
  ///                          considered as the "best move". If no move in a given
  ///                          position meets this threshold, the entire row for that
  ///                          position is excluded from the result set.
  ///                          Defaults to `5`.
  /// - [userColor]            Filter by the side the user played: `'white'`,
  ///                          `'black'`, or `''` (no filter, both sides).
  /// - [minOccurrences]       Minimum number of times the user must have played
  ///                          a given move for it to appear in the results.
  ///                          Defaults to `1`.
  /// - [gameId]               Restrict results to a single game (its Lichess
  ///                          game id). Pass empty string to disable this
  ///                          filter and consider all imported games.
  /// - [improvementPercent]   Minimum relative improvement required for a
  ///
  /// ## ECO filtering
  ///
  /// [ecoSuperGroup] and [ecoGroup] are applied as `WHERE` clauses on the
  /// outer `SELECT` that wraps the `UNION ALL` of both CTEs. The CTEs already
  /// expose `eco_super_group` and `eco_group` columns from the `LEFT JOIN`
  /// against [fen_opening_infos], so no structural change to the CTEs is
  /// needed.
  ///
  /// Passing `''` (empty string) for either filter means "no filter" — the
  /// `WHERE` clause is omitted for that column.
  ///
  /// When [ecoGroup] is set, [ecoSuperGroup] is redundant (every group
  /// belongs to exactly one super‑group) but harmless — both conditions
  /// are `AND`ed so results are always correct.
  ///
  /// ## Minimum frequency threshold
  ///
  /// ## Minimum frequency threshold
  ///
  /// [minFrequency] controls the reliability of both sides of the
  /// comparison: the move the user played and the best alternative.
  /// A move — played or candidate — is only considered if it has at
  /// least [minFrequency] total games in [opening_move_stats].
  ///
  /// If the user's played move itself doesn't meet the threshold, the
  /// row is excluded entirely. If the played move qualifies but no
  /// alternative move does, the row is also excluded (via
  /// `margin IS NOT NULL`), since no reliable "best move" exists to
  /// suggest.
  ///
  ///
  /// ## Pagination
  ///
  /// The query uses an internal page size of 30 rows. The [page] parameter
  /// determines the offset (`page * 30`). Results are ordered according to
  /// [sortByOccurrences] and the ordering is applied before pagination.
  Future<List<OpeningImprovementRow>> getImprovementMoves({
    required String speed,
    required bool sortByOccurrences,
    required int page,
    String ecoSuperGroup = '',
    String ecoGroup = '',
    int minFrequency = minFreqInOpeningStats,
    String userColor = '',
    int minOccurrences = 1,
    String gameId = '',
    int improvementPercent = minImprovementPercent,
  }) async {
    final offset = page * _pageSize;

    final orderClause = sortByOccurrences
        ? 'occurrences DESC, margin DESC'
        : 'margin DESC, occurrences DESC';

    // Build optional ECO WHERE clauses for the outer SELECT.
    // Applied after the UNION ALL so both white_moves and black_moves
    // are filtered with a single condition.
    final ecoSuperFilter = ecoSuperGroup.isNotEmpty
        ? "AND eco_super_group = '$ecoSuperGroup'"
        : '';
    final ecoGroupFilter = ecoGroup.isNotEmpty
        ? "AND eco_group = '$ecoGroup'"
        : '';
    final occurrencesFilter = "AND occurrences >= $minOccurrences";

    final userColorFilter = userColor.isEmpty
        ? ''
        : 'AND user_is_white = ${userColor == 'white' ? 1 : 0}';

    final gameIdFilter = gameId.isNotEmpty ? "AND ga.game_id = '$gameId'" : '';

    // Improvement percentage filter:
    // best_win_pct must be at least played_win_pct * (1 + improvementPercent/100)
    final improvementFilter = improvementPercent > 0
        ? 'AND best_win_pct >= played_win_pct * (1 + $improvementPercent / 100.0)'
        : '';

    // The query is split into two CTEs (white_moves / black_moves) to avoid
    // SQLite's restriction on correlated subqueries referencing outer columns.
    //
    // Both CTEs share the same structure; the only differences are:
    //   - white_moves: user_is_white = 1, half_move = 0, win% = white/total
    //   - black_moves: user_is_white = 0, half_move = 1, win% = black/total
    //
    // The LEFT JOIN on fen_opening_infos (foi) adds ECO columns.
    // It must be LEFT JOIN — not INNER JOIN — so positions without a
    // computed FenOpeningInfo still appear in the results.
    final rows = await customSelect(
      '''
WITH
white_moves AS (
  SELECT
    gm.fen_before,
    gm.san                                AS played_san,
    played.move_uci                       AS played_uci,
    1                                     AS user_is_white,
    COUNT(*)                              AS occurrences,
    MAX(played.global_white)              AS global_white,
    MAX(played.global_draws)              AS global_draws,
    MAX(played.global_black)              AS global_black,
    MAX(played.average_rating)            AS average_rating,
    MAX(played.date_retrieved)            AS date_retrieved,
    SUM(played.white)                     AS played_white,
    SUM(played.draws)                     AS played_draws,
    SUM(played.black)                     AS played_black,
    CAST(SUM(played.white) AS REAL)
      / (SUM(played.white) + SUM(played.draws) + SUM(played.black))
                                          AS played_win_pct,
    (
      SELECT MAX(CAST(oms2.white AS REAL) / (oms2.white + oms2.draws + oms2.black))
      FROM opening_move_stats oms2
      WHERE oms2.fen            = gm.fen_before
        AND oms2.filter_speed   = ''
        AND oms2.filter_variant = 'standard'
        AND oms2.filter_ratings = ''
        AND oms2.filter_since   = ''
        AND (oms2.white + oms2.draws + oms2.black) >= $minFrequency
    )                                     AS best_win_pct,
    (
      SELECT oms3.move_uci
      FROM opening_move_stats oms3
      WHERE oms3.fen            = gm.fen_before
        AND oms3.filter_speed   = ''
        AND oms3.filter_variant = 'standard'
        AND oms3.filter_ratings = ''
        AND oms3.filter_since   = ''
        AND (oms3.white + oms3.draws + oms3.black) >= $minFrequency
      ORDER BY
        CAST(oms3.white AS REAL) / (oms3.white + oms3.draws + oms3.black) DESC,
        (oms3.white + oms3.draws + oms3.black) DESC
      LIMIT 1
    )                                     AS best_move_uci,
    (
      SELECT oms4.move_san
      FROM opening_move_stats oms4
      WHERE oms4.fen            = gm.fen_before
        AND oms4.filter_speed   = ''
        AND oms4.filter_variant = 'standard'
        AND oms4.filter_ratings = ''
        AND oms4.filter_since   = ''
        AND (oms4.white + oms4.draws + oms4.black) >= $minFrequency
      ORDER BY
        CAST(oms4.white AS REAL) / (oms4.white + oms4.draws + oms4.black) DESC,
        (oms4.white + oms4.draws + oms4.black) DESC
      LIMIT 1
    )                                     AS best_move_san,
    (
      SELECT MAX(CAST(oms5.white AS REAL) / (oms5.white + oms5.draws + oms5.black))
      FROM opening_move_stats oms5
      WHERE oms5.fen            = gm.fen_before
        AND oms5.filter_speed   = ''
        AND oms5.filter_variant = 'standard'
        AND oms5.filter_ratings = ''
        AND oms5.filter_since   = ''
        AND (oms5.white + oms5.draws + oms5.black) >= $minFrequency
    ) - CAST(SUM(played.white) AS REAL)
        / (SUM(played.white) + SUM(played.draws) + SUM(played.black))
                                          AS margin,
    -- ECO fields from fen_opening_infos (LEFT JOIN — may be NULL)
    foi.display_eco                       AS display_eco,
    foi.display_name                      AS display_name,
    foi.eco_group                         AS eco_group,
    foi.eco_group_name                    AS eco_group_name,
    foi.eco_super_group                   AS eco_super_group,
    foi.eco_super_group_name              AS eco_super_group_name
  FROM game_moves gm
  JOIN game_annotations ga
    ON ga.game_id = gm.game_id
  JOIN opening_move_stats played
    ON  played.fen            = gm.fen_before
    AND played.move_san       = gm.san
    AND played.filter_speed   = ''
    AND played.filter_variant = 'standard'
    AND played.filter_ratings = ''
    AND played.filter_since   = ''
    AND (played.white + played.draws + played.black) >= $minFrequency
  LEFT JOIN fen_opening_infos foi
    ON foi.fen = gm.fen_before
  WHERE ga.user_is_white = 1
    AND gm.half_move = 0
    AND gm.fen_before IS NOT NULL
    $gameIdFilter
  GROUP BY gm.fen_before, played.move_uci
),

black_moves AS (
  SELECT
    gm.fen_before,
    gm.san                                AS played_san,
    played.move_uci                       AS played_uci,
    0                                     AS user_is_white,
    COUNT(*)                              AS occurrences,
    MAX(played.global_white)              AS global_white,
    MAX(played.global_draws)              AS global_draws,
    MAX(played.global_black)              AS global_black,
    MAX(played.average_rating)            AS average_rating,
    MAX(played.date_retrieved)            AS date_retrieved,
    SUM(played.white)                     AS played_white,
    SUM(played.draws)                     AS played_draws,
    SUM(played.black)                     AS played_black,
    CAST(SUM(played.black) AS REAL)
      / (SUM(played.white) + SUM(played.draws) + SUM(played.black))
                                          AS played_win_pct,
    (
      SELECT MAX(CAST(oms2.black AS REAL) / (oms2.white + oms2.draws + oms2.black))
      FROM opening_move_stats oms2
      WHERE oms2.fen            = gm.fen_before
        AND oms2.filter_speed   = ''
        AND oms2.filter_variant = 'standard'
        AND oms2.filter_ratings = ''
        AND oms2.filter_since   = ''
        AND (oms2.white + oms2.draws + oms2.black) >= $minFrequency
    )                                     AS best_win_pct,
    (
      SELECT oms3.move_uci
      FROM opening_move_stats oms3
      WHERE oms3.fen            = gm.fen_before
        AND oms3.filter_speed   = ''
        AND oms3.filter_variant = 'standard'
        AND oms3.filter_ratings = ''
        AND oms3.filter_since   = ''
        AND (oms3.white + oms3.draws + oms3.black) >= $minFrequency
      ORDER BY
        CAST(oms3.black AS REAL) / (oms3.white + oms3.draws + oms3.black) DESC,
        (oms3.white + oms3.draws + oms3.black) DESC
      LIMIT 1
    )                                     AS best_move_uci,
    (
      SELECT oms4.move_san
      FROM opening_move_stats oms4
      WHERE oms4.fen            = gm.fen_before
        AND oms4.filter_speed   = ''
        AND oms4.filter_variant = 'standard'
        AND oms4.filter_ratings = ''
        AND oms4.filter_since   = ''
        AND (oms4.white + oms4.draws + oms4.black) >= $minFrequency
      ORDER BY
        CAST(oms4.black AS REAL) / (oms4.white + oms4.draws + oms4.black) DESC,
        (oms4.white + oms4.draws + oms4.black) DESC
      LIMIT 1
    )                                     AS best_move_san,
    (
      SELECT MAX(CAST(oms5.black AS REAL) / (oms5.white + oms5.draws + oms5.black))
      FROM opening_move_stats oms5
      WHERE oms5.fen            = gm.fen_before
        AND oms5.filter_speed   = ''
        AND oms5.filter_variant = 'standard'
        AND oms5.filter_ratings = ''
        AND oms5.filter_since   = ''
        AND (oms5.white + oms5.draws + oms5.black) >= $minFrequency
    ) - CAST(SUM(played.black) AS REAL)
        / (SUM(played.white) + SUM(played.draws) + SUM(played.black))
                                          AS margin,
    -- ECO fields from fen_opening_infos (LEFT JOIN — may be NULL)
    foi.display_eco                       AS display_eco,
    foi.display_name                      AS display_name,
    foi.eco_group                         AS eco_group,
    foi.eco_group_name                    AS eco_group_name,
    foi.eco_super_group                   AS eco_super_group,
    foi.eco_super_group_name              AS eco_super_group_name
  FROM game_moves gm
  JOIN game_annotations ga
    ON ga.game_id = gm.game_id
  JOIN opening_move_stats played
    ON  played.fen            = gm.fen_before
    AND played.move_san       = gm.san
    AND played.filter_speed   = ''
    AND played.filter_variant = 'standard'
    AND played.filter_ratings = ''
    AND played.filter_since   = ''
     AND (played.white + played.draws + played.black) >= $minFrequency
  -- LEFT JOIN: positions without a FenOpeningInfo still appear; ECO cols = NULL.
  LEFT JOIN fen_opening_infos foi
    ON foi.fen = gm.fen_before
  WHERE ga.user_is_white = 0
    AND gm.half_move = 1
    AND gm.fen_before IS NOT NULL
    $gameIdFilter
   
  GROUP BY gm.fen_before, played.move_uci
)

SELECT * FROM (
  SELECT * FROM white_moves
  UNION ALL
  SELECT * FROM black_moves
)
WHERE 1=1
  $ecoSuperFilter
  $ecoGroupFilter
  $occurrencesFilter
  $userColorFilter
  $improvementFilter
  AND margin IS NOT NULL
ORDER BY $orderClause
LIMIT $_pageSize OFFSET $offset
    ''',
      readsFrom: {
        db.gameMoves,
        db.gameAnnotations,
        db.openingMoveStats,
        db.fenOpeningInfos,
      },
    ).get();

    return rows.map(_mapRow).toList();
  }

  /// Maps a raw [QueryRow] to an [OpeningImprovementRow].
  ///
  /// Nullable ECO columns use [readNullable] because the LEFT JOIN on
  /// [fen_opening_infos] can produce SQL NULLs for unclassified positions.
  OpeningImprovementRow _mapRow(QueryRow row) {
    return OpeningImprovementRow(
      fenBefore: row.read<String>('fen_before'),
      playedSan: row.read<String>('played_san'),
      playedUci: row.read<String>('played_uci'),
      occurrences: row.read<int>('occurrences'),
      userIsWhite: row.read<bool>('user_is_white'),
      playedWhite: row.read<int>('played_white'),
      playedDraws: row.read<int>('played_draws'),
      playedBlack: row.read<int>('played_black'),
      globalWhite: row.read<int>('global_white'),
      globalDraws: row.read<int>('global_draws'),
      globalBlack: row.read<int>('global_black'),
      averageRating: row.read<int>('average_rating'),
      dateRetrieved: row.read<String>('date_retrieved'),
      bestWinPct: row.read<double>('best_win_pct'),
      bestMoveUci: row.read<String>('best_move_uci'),
      bestMoveSan: row.read<String>('best_move_san'),
      // Nullable ECO fields from the LEFT JOIN.
      displayEco: row.readNullable<String>('display_eco'),
      displayName: row.readNullable<String>('display_name'),
      ecoGroup: row.readNullable<String>('eco_group'),
      ecoGroupName: row.readNullable<String>('eco_group_name'),
      ecoSuperGroup: row.readNullable<String>('eco_super_group'),
      ecoSuperGroupName: row.readNullable<String>('eco_super_group_name'),
    );
  }
}
