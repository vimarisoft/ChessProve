// data/datasources/local/daos/game_error_stats_dao.dart
//
// Read-only DAO for the dedicated error-stats screen. Every public method
// accepts a `BlunderCommonCriteria` so the same filters used by the blunder
// review / trainer are applied here without duplication of UI state.
//
// ## Return types
//
// All public methods return **raw records (DTOs)**, never domain entities.
// Mapping to `ErrorStats` / `TagCount` / `WeeklyErrorCount` is the job of
// `ErrorStatsRepositoryImpl`. Keeping the data layer free of domain types
// (other than `MoveTag`, which is the persisted enum) preserves the
// dependency direction.
// The criteria's window restricts overview, tagCounts and weeklyTrend;
//  gameCount and weeklyGames ignore it."

import 'package:drift/drift.dart';
import 'package:chess_prove/data/datasources/local/tables/game_annotations.dart';

import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart'
    show ReviewedFilter;
import 'package:chess_prove/domain/entities/division.dart' show GamePhase;
import 'package:chess_prove/domain/entities/error_window.dart';
import 'package:chess_prove/domain/entities/move_tag.dart'
    show MoveTag, MoveTagCategory, MoveTagSelection;

import '../database/database.dart';
import '../tables/game_move_annotations.dart';
import '../tables/game_move_tags.dart';
import '../tables/game_moves.dart';
import '../tables/games.dart';

part 'game_error_stats_dao.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Raw result records (private — not exported)
// ─────────────────────────────────────────────────────────────────────────────

/// Raw row returned by [GameErrorStatsDao.overview].
typedef OverviewRow = ({int total, int reviewed});

/// Raw row returned by [GameErrorStatsDao.statsByCategory].
///
/// `MoveTag` is used rather than its `name` because the enum is the
/// persisted type (`textEnum<MoveTag>` in [GameMoveTags]).
typedef TagCountRow = ({MoveTag tag, int moves});

/// Raw row returned by [GameErrorStatsDao.weeklyTrend]. [weekMs] is the Unix
/// epoch millisecond of the Monday of that ISO week (UTC).
typedef WeeklyCountRow = ({int weekMs, int errors});

/// Raw row returned by [GameErrorStatsDao.weeklyGames]. [weekMs] follows the
/// same convention as [WeeklyCountRow].
typedef WeeklyGamesRow = ({int weekMs, int games});

@DriftAccessor(
  tables: [
    GameMoves,
    GameMoveAnnotations,
    GameMoveTags,
    Games,
    GameAnnotations,
  ],
)
class GameErrorStatsDao extends DatabaseAccessor<AppDatabase>
    with _$GameErrorStatsDaoMixin {
  GameErrorStatsDao(super.db);

  // ── Public API ────────────────────────────────────────────────────────────
  /// Total errors + reviewed count under [criteria].
  Future<OverviewRow> overview(BlunderCommonCriteria criteria) async {
    // The join is 1:1 with `game_move_annotations`, so the result set is
    // bounded by the number of annotated errors (hundreds at most).
    final rows = await _errorsQuery(criteria).get();
    var reviewed = 0;
    for (final row in rows) {
      if (row.readTable(gameMoveAnnotations).reviewed) reviewed++;
    }
    return (total: rows.length, reviewed: reviewed);
  }

  /// Per-tag counts under [criteria], restricted to [category] when given
  /// (all tags otherwise). Tags with zero occurrences are omitted; the caller
  /// completes the legend from [MoveTag.of] when it needs a stable list.
  Future<List<TagCountRow>> tagCounts(
    BlunderCommonCriteria criteria, {
    MoveTagCategory? category,
  }) async {
    final categoryTags = category == null ? null : MoveTag.of(category);
    if (categoryTags != null && categoryTags.isEmpty) return const [];

    final query = _errorsQuery(
      criteria,
      extraJoins: [
        innerJoin(
          gameMoveTags,
          gameMoveTags.gameId.equalsExp(gameMoveAnnotations.gameId) &
              gameMoveTags.moveNumber.equalsExp(
                gameMoveAnnotations.moveNumber,
              ) &
              gameMoveTags.halfMove.equalsExp(gameMoveAnnotations.halfMove),
        ),
      ],
    );
    if (categoryTags != null) {
      query.where(gameMoveTags.tag.isInValues(categoryTags));
    }

    final counts = <MoveTag, int>{};
    for (final row in await query.get()) {
      counts.update(
        row.readTable(gameMoveTags).tag,
        (v) => v + 1,
        ifAbsent: () => 1,
      );
    }
    return [for (final e in counts.entries) (tag: e.key, moves: e.value)];
  }

  /// Errors per ISO week under [criteria], within [fromMs]..[toMs] inclusive.
  ///
  /// Week truncation mirrors `GameStatsDao.weeklySnapshotsRaw`: SQLite has no
  /// ISO-week function, so day-level integer arithmetic on `created_at` is
  /// used to land on the Monday 00:00 UTC of that week.
  Future<List<WeeklyCountRow>> weeklyTrend({
    required BlunderCommonCriteria criteria,
    required int fromMs,
    required int toMs,
  }) async {
    final query = _errorsQuery(criteria)
      ..addColumns([db.games.createdAt])
      ..where(db.games.createdAt.isBetweenValues(fromMs, toMs));

    final perWeek = <int, int>{};
    for (final row in await query.get()) {
      final weekMs = _mondayMsUtc(row.read(db.games.createdAt)!);
      perWeek.update(weekMs, (v) => v + 1, ifAbsent: () => 1);
    }
    final sorted = perWeek.keys.toList()..sort();
    return [for (final w in sorted) (weekMs: w, errors: perWeek[w]!)];
  }

  /// Games per ISO week under the game-level parts of [criteria] (date and
  /// opening), within [fromMs]..[toMs] inclusive. Move-level filters (tags,
  /// phase, reviewed) are deliberately ignored: this is the denominator of
  /// the errors-per-game average.
  Future<List<WeeklyGamesRow>> weeklyGames({
    required BlunderCommonCriteria criteria,
    required int fromMs,
    required int toMs,
  }) async {
    final query = selectOnly(db.games)
      ..addColumns([db.games.createdAt])
      ..where(db.games.createdAt.isBetweenValues(fromMs, toMs));
    final eco = _ecoPredicate(criteria.ecoSuperGroup, criteria.ecoGroup);
    if (eco != null) query.where(eco);
    final date = _datePredicate(criteria.dateFrom, criteria.dateTo);
    if (date != null) query.where(date);

    final perWeek = <int, int>{};
    for (final row in await query.get()) {
      final weekMs = _mondayMsUtc(row.read(db.games.createdAt)!);
      perWeek.update(weekMs, (v) => v + 1, ifAbsent: () => 1);
    }
    final sorted = perWeek.keys.toList()..sort();
    return [for (final w in sorted) (weekMs: w, games: perWeek[w]!)];
  }

  // ── Query building ────────────────────────────────────────────────────────

  /// Joins that expose the move, game and game-annotation columns to the
  /// criteria predicates. None of them adds columns to the result.
  List<Join> _criteriaJoins() => [
    innerJoin(
      gameMoves,
      gameMoves.gameId.equalsExp(gameMoveAnnotations.gameId) &
          gameMoves.moveNumber.equalsExp(gameMoveAnnotations.moveNumber) &
          gameMoves.halfMove.equalsExp(gameMoveAnnotations.halfMove),
      useColumns: false,
    ),
    innerJoin(
      db.games,
      db.games.id.equalsExp(gameMoveAnnotations.gameId),
      useColumns: false,
    ),
    innerJoin(
      db.gameAnnotations,
      db.gameAnnotations.gameId.equalsExp(gameMoveAnnotations.gameId),
      useColumns: false,
    ),
  ];

  /// Analyzed errors under [criteria], without the window. Selects the
  /// annotation columns plus those of [extraJoins].
  JoinedSelectStatement<HasResultSet, dynamic> _filteredErrors(
    BlunderCommonCriteria criteria, {
    List<Join> extraJoins = const [],
  }) {
    final query = select(gameMoveAnnotations).join([
      ..._criteriaJoins(),
      ...extraJoins,
    ])..where(_hasTagIn(null)); // analyzed errors only
    _applyCriteria(query, criteria);
    return query;
  }

  /// [_filteredErrors] restricted to `criteria.window` when it has one. The
  /// window already applies the criteria, so repeating them on the outer
  /// query is redundant but harmless.
  JoinedSelectStatement<HasResultSet, dynamic> _errorsQuery(
    BlunderCommonCriteria criteria, {
    List<Join> extraJoins = const [],
  }) {
    final window = criteria.window;
    return _filteredErrors(
      criteria,
      extraJoins: [
        ...extraJoins,
        if (window != null) _windowJoin(criteria, window),
      ],
    );
  }

  /// Joins the errors selected by [window] (most recent first, with a total
  /// order so the cut is stable) as a derived table keyed by the annotation
  /// primary key.
  Join _windowJoin(BlunderCommonCriteria criteria, ErrorWindow window) {
    final selected = _filteredErrors(criteria)
      ..orderBy([
        OrderingTerm.desc(db.games.createdAt),
        OrderingTerm.asc(gameMoveAnnotations.gameId),
        OrderingTerm.desc(gameMoveAnnotations.moveNumber),
        OrderingTerm.desc(gameMoveAnnotations.halfMove),
      ])
      ..limit(window.limit, offset: window.skip);
    final keys = Subquery(selected, 'error_window');
    return innerJoin(
      keys,
      keys
              .ref(gameMoveAnnotations.gameId)
              .equalsExp(gameMoveAnnotations.gameId) &
          keys
              .ref(gameMoveAnnotations.moveNumber)
              .equalsExp(gameMoveAnnotations.moveNumber) &
          keys
              .ref(gameMoveAnnotations.halfMove)
              .equalsExp(gameMoveAnnotations.halfMove),
      useColumns: false,
    );
  }
  // ── Predicates (unchanged, identical to the ones in GameMovesDao) ─────────

  void _applyCriteria(
    JoinedSelectStatement<HasResultSet, dynamic> query,
    BlunderCommonCriteria criteria,
  ) {
    final tags = _tagsPredicate(criteria.tags);
    if (tags != null) query.where(tags);
    final reviewed = _reviewedPredicate(criteria.reviewedFilter);
    if (reviewed != null) query.where(reviewed);
    final phase = _phasePredicate(criteria.phases);
    if (phase != null) query.where(phase);
    final eco = _ecoPredicate(criteria.ecoSuperGroup, criteria.ecoGroup);
    if (eco != null) query.where(eco);
    final date = _datePredicate(criteria.dateFrom, criteria.dateTo);
    if (date != null) query.where(date);
  }

  Expression<bool> _hasTagIn(Iterable<MoveTag>? tags) {
    return existsQuery(
      selectOnly(gameMoveTags)
        ..addColumns([gameMoveTags.tag])
        ..where(
          gameMoveTags.gameId.equalsExp(gameMoveAnnotations.gameId) &
              gameMoveTags.moveNumber.equalsExp(
                gameMoveAnnotations.moveNumber,
              ) &
              gameMoveTags.halfMove.equalsExp(gameMoveAnnotations.halfMove) &
              (tags == null
                  ? const Constant(true)
                  : gameMoveTags.tag.isInValues(tags)),
        ),
    );
  }

  Expression<bool>? _tagsPredicate(Set<MoveTag> selected) {
    final predicates = selected.byCategory.values.map(_hasTagIn).toList();
    return predicates.isEmpty ? null : predicates.reduce((a, b) => a & b);
  }

  Expression<bool>? _reviewedPredicate(
    ReviewedFilter filter,
  ) => switch (filter) {
    ReviewedFilter.all => null,
    ReviewedFilter.reviewedOnly => gameMoveAnnotations.reviewed.equals(true),
    ReviewedFilter.unreviewedOnly => gameMoveAnnotations.reviewed.equals(false),
    ReviewedFilter.newOnly => gameMoveAnnotations.timesSeen.equals(0),
  };

  Expression<bool>? _phasePredicate(Set<GamePhase> phases) => phases.isEmpty
      ? null
      : gameMoves.phase.isIn(phases.map((p) => p.index).toList());

  Expression<bool>? _ecoPredicate(String superGroup, String group) {
    if (superGroup.isEmpty) return null;
    final isNull = db.games.openingEco.isNull();
    if (group.isEmpty) {
      return isNull | db.games.openingEco.like('$superGroup%');
    }
    return isNull |
        (db.games.openingEco.like('$superGroup%') &
            db.games.openingEco.like('$group%'));
  }

  Expression<bool>? _datePredicate(DateTime? from, DateTime? to) {
    final predicates = <Expression<bool>>[];
    if (from != null) {
      final fromMs = DateTime(
        from.year,
        from.month,
        from.day,
      ).millisecondsSinceEpoch;
      predicates.add(db.games.createdAt.isBiggerOrEqualValue(fromMs));
    }
    if (to != null) {
      final toExclusiveMs = DateTime(
        to.year,
        to.month,
        to.day,
      ).add(const Duration(days: 1)).millisecondsSinceEpoch;
      predicates.add(db.games.createdAt.isSmallerThanValue(toExclusiveMs));
    }
    if (predicates.isEmpty) return null;
    return predicates.reduce((a, b) => a & b);
  }

  static int _mondayMsUtc(int ms) {
    const day = 86400000;
    final days = ms ~/ day;
    final dow = (days + 3) % 7; // 0 = Monday (1970-01-01 was a Thursday)
    return (days - dow) * day;
  }

  /// Number of games under the game-level parts of [criteria] (date and
  /// opening). Move-level filters are ignored on purpose.
  Future<int> gameCount(BlunderCommonCriteria criteria) async {
    final count = db.games.id.count();
    final query = selectOnly(db.games)..addColumns([count]);
    final eco = _ecoPredicate(criteria.ecoSuperGroup, criteria.ecoGroup);
    if (eco != null) query.where(eco);
    final date = _datePredicate(criteria.dateFrom, criteria.dateTo);
    if (date != null) query.where(date);
    return (await query.getSingle()).read(count) ?? 0;
  }
}
