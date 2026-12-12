import 'package:drift/drift.dart';
import 'package:chess_prove/data/datasources/local/tables/game_move_annotations.dart';
import 'package:chess_prove/data/datasources/local/tables/game_move_tags.dart';
import 'package:chess_prove/data/datasources/local/tables/opening_move_stats.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/entities/division.dart';
import 'package:chess_prove/domain/entities/move_tag.dart'
    show MoveTag, MoveTagSelection;

import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_state.dart';
import '../database/database.dart';
import '../tables/game_moves.dart';

part 'game_moves_dao.g.dart';

@DriftAccessor(
  tables: [GameMoves, GameMoveAnnotations, GameMoveTags, OpeningMoveStats],
)
class GameMovesDao extends DatabaseAccessor<AppDatabase>
    with _$GameMovesDaoMixin {
  GameMovesDao(super.db);

  // Inserts or updates a move (using the UNIQUE constraint)
  Future<void> upsertMove(GameMovesCompanion move) {
    return into(gameMoves).insertOnConflictUpdate(move);
  }

  // Inserts multiple moves of a game (useful after parsing)
  // Bulk upsert (insert or update on conflict)
  Future<void> upsertMoves(
    List<GameMovesCompanion> moveCompanions,
    List<GameMoveAnnotationsCompanion> annotationCompanions,
  ) async {
    await db.transaction(() async {
      await db.batch((batch) {
        batch.insertAllOnConflictUpdate(db.gameMoves, moveCompanions);
        batch.insertAllOnConflictUpdate(
          db.gameMoveAnnotations,
          annotationCompanions,
        );
      });
    });
  }

  // Gets all moves of a game, sorted
  Future<List<GameMoveDTO>> getMovesForGame(String gameId) {
    return (select(gameMoves)
          ..where((t) => t.gameId.equals(gameId))
          ..orderBy([
            (t) => OrderingTerm(expression: t.moveNumber),
            (t) => OrderingTerm(expression: t.halfMove),
          ]))
        .get();
  }

  // Stream for reactivity (if you want to watch for changes in the moves)
  Stream<List<GameMoveDTO>> watchMovesForGame(String gameId) {
    return (select(gameMoves)
          ..where((t) => t.gameId.equals(gameId))
          ..orderBy([
            (t) => OrderingTerm(expression: t.moveNumber),
            (t) => OrderingTerm(expression: t.halfMove),
          ]))
        .watch();
  }

  Future<List<(GameMoveDTO, GameMoveAnnotationDTO?)>> getMovesWithAnnotations(
    String gameId,
  ) async {
    final query =
        (select(gameMoves).join([
          leftOuterJoin(
            gameMoveAnnotations,
            gameMoveAnnotations.gameId.equalsExp(gameMoves.gameId) &
                gameMoveAnnotations.moveNumber.equalsExp(gameMoves.moveNumber) &
                gameMoveAnnotations.halfMove.equalsExp(gameMoves.halfMove),
          ),
        ])..where(gameMoves.gameId.equals(gameId)))..orderBy([
          OrderingTerm.asc(gameMoves.moveNumber),
          OrderingTerm.asc(gameMoves.halfMove),
        ]);
    final rows = await query.get();

    return rows
        .map(
          (row) => (
            row.readTable(gameMoves),
            row.readTableOrNull(gameMoveAnnotations),
          ),
        )
        .toList();
  }

  Stream<List<(GameMoveDTO, GameMoveAnnotationDTO?)>> watchMovesWithAnnotations(
    String gameId,
  ) {
    final query =
        select(gameMoves).join([
            leftOuterJoin(
              gameMoveAnnotations,
              gameMoveAnnotations.gameId.equalsExp(gameMoves.gameId) &
                  gameMoveAnnotations.moveNumber.equalsExp(
                    gameMoves.moveNumber,
                  ) &
                  gameMoveAnnotations.halfMove.equalsExp(gameMoves.halfMove),
            ),
          ])
          ..where(gameMoves.gameId.equals(gameId))
          ..orderBy([
            OrderingTerm.asc(gameMoves.moveNumber),
            OrderingTerm.asc(gameMoves.halfMove),
          ]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final moveDTO = row.readTable(gameMoves);
        final annotationDTO = row.readTableOrNull(gameMoveAnnotations);
        return (moveDTO, annotationDTO);
      }).toList();
    });
  }

  // Get annotation by key
  Future<GameMoveAnnotationDTO?> getAnnotation(
    String gameId,
    int moveNumber,
    int halfMove,
  ) {
    return (select(gameMoveAnnotations)
          ..where((t) => t.gameId.equals(gameId))
          ..where((t) => t.moveNumber.equals(moveNumber))
          ..where((t) => t.halfMove.equals(halfMove)))
        .getSingleOrNull();
  }

  // Insert or update annotation
  Future<void> upsertAnnotation(GameMoveAnnotationsCompanion annotation) {
    return into(gameMoveAnnotations).insertOnConflictUpdate(annotation);
  }

  // Get all unreviewed blunders of a game
  Future<List<GameMoveAnnotationDTO>> getUnreviewedBlunders(String gameId) {
    return (select(gameMoveAnnotations)
          ..where((t) => t.gameId.equals(gameId))
          ..where((t) => _hasTagIn(null))
          ..where((t) => t.reviewed.equals(false)))
        .get();
  }

  // Get all unreviewed moves in any game
  Future<List<(GameMoveDTO, GameMoveAnnotationDTO?)>>
  getAllUnreviewedMoves() async {
    final query = (select(gameMoves).join([
      innerJoin(
        gameMoveAnnotations,
        gameMoveAnnotations.gameId.equalsExp(gameMoves.gameId) &
            gameMoveAnnotations.moveNumber.equalsExp(gameMoves.moveNumber) &
            gameMoveAnnotations.halfMove.equalsExp(gameMoves.halfMove),
      ),
    ])..where(gameMoveAnnotations.reviewed.equals(false)));

    final results = await query.get();

    return results
        .map(
          (row) => (
            row.readTable(gameMoves),
            row.readTableOrNull(gameMoveAnnotations),
          ),
        )
        .toList();
  }

  // Get all blunders and misses
  Future<List<(GameMoveDTO, GameMoveAnnotationDTO?)>>
  getAllBlunderAndLostOpportunityMoves() async {
    final query = (select(gameMoves).join([
      innerJoin(
        gameMoveAnnotations,
        gameMoveAnnotations.gameId.equalsExp(gameMoves.gameId) &
            gameMoveAnnotations.moveNumber.equalsExp(gameMoves.moveNumber) &
            gameMoveAnnotations.halfMove.equalsExp(gameMoves.halfMove),
      ),
    ])..where(_hasTagIn(null)));

    final results = await query.get();

    return results
        .map(
          (row) => (
            row.readTable(gameMoves),
            row.readTableOrNull(gameMoveAnnotations),
          ),
        )
        .toList();
  }

  // Mark as reviewed
  Future<void> markAsReviewed(String gameId, int moveNumber, int halfMove) {
    return (update(gameMoveAnnotations)
          ..where((t) => t.gameId.equals(gameId))
          ..where((t) => t.moveNumber.equals(moveNumber))
          ..where((t) => t.halfMove.equals(halfMove)))
        .write(const GameMoveAnnotationsCompanion(reviewed: Value(true)));
  }

  /// Reactive list of the annotations flagged as reviewed.
  Stream<List<GameMoveAnnotationDTO>> watchReviewedAnnotations() {
    return (select(
      gameMoveAnnotations,
    )..where((t) => t.reviewed.equals(true))).watch();
  }

  // Update blunder status
  Future<void> setBlunder(
    String gameId,
    int moveNumber,
    int halfMove,
    bool isBlunder,
  ) {
    return (update(gameMoveAnnotations)
          ..where((t) => t.gameId.equals(gameId))
          ..where((t) => t.moveNumber.equals(moveNumber))
          ..where((t) => t.halfMove.equals(halfMove)))
        .write(GameMoveAnnotationsCompanion(isBlunder: Value(isBlunder)));
  }

  Future<void> upsertMovesWithDefaultAnnotations(
    List<GameMovesCompanion> moves,
  ) async {
    return batch((batch) {
      batch.insertAllOnConflictUpdate(gameMoves, moves);
      batch.insertAll(
        gameMoveAnnotations,
        moves
            .map(
              (m) => GameMoveAnnotationsCompanion(
                gameId: m.gameId,
                moveNumber: m.moveNumber,
                halfMove: m.halfMove,

                reviewed: const Value(false),
              ),
            )
            .toList(),
        mode: InsertMode
            .insertOrIgnore, // Only inserts if it doesn't exist and leaves existing ones untouched
      );
    });
  }

  /// Returns a sample of annotated error moves (blunders and/or missed
  /// opportunities) that match the given filter criteria, ordered according
  /// to [sortOrder].
  ///
  /// ## Parameters
  ///
  /// - [limit]                    : Maximum number of rows to return.
  ///
  /// - [reviewedFilter]           : reviewed/seen-status predicate.
  /// - [sortOrder]                : ordering strategy.
  /// - [tags]: OR restriction inside a category, AND between categories.
  ///   Empty means no restriction.
  /// - [phases]                   : multi-select restriction on
  ///   `game_moves.phase`, compared via [GamePhase.index]. Empty means no
  ///   restriction.
  /// - [ecoSuperGroup] / [ecoGroup] : prefix match on `games.openingEco`.
  ///   Empty [ecoSuperGroup] disables opening filtering entirely; a `null`
  ///   `openingEco` value always passes, matching the same "don't hide
  ///   unenriched data" rule used by the blunder review screen.
  /// - [dateFromMs] / [dateToMs]  : optional bounds on `games.createdAt`.
  Future<List<(GameMoveDTO, GameMoveAnnotationDTO?)>> getErrorMovesForTraining({
    required int limit,

    required ReviewedFilter reviewedFilter,
    required BlunderTrainerSortOrder sortOrder,
    Set<MoveTag> tags = const {},
    Set<GamePhase> phases = const {},
    String ecoSuperGroup = '',
    String ecoGroup = '',
    int? dateFromMs,
    int? dateToMs,
  }) async {
    // ── Reviewed/seen-status predicate ──────────────────────────────────────
    Expression<bool>? reviewedPredicate;
    switch (reviewedFilter) {
      case ReviewedFilter.reviewedOnly:
        reviewedPredicate = gameMoveAnnotations.reviewed.equals(true);
      case ReviewedFilter.unreviewedOnly:
        reviewedPredicate = gameMoveAnnotations.reviewed.equals(false);
      case ReviewedFilter.newOnly:
        reviewedPredicate = gameMoveAnnotations.timesSeen.equals(0);
      case ReviewedFilter.all:
        break;
    }

    // ── Game-phase predicate ──────────────────────────────────────────────────
    Expression<bool>? phasePredicate;
    if (phases.isNotEmpty) {
      phasePredicate = gameMoves.phase.isIn(
        phases.map((p) => p.index).toList(),
      );
    }

    // ── Join: game_moves → game_move_annotations → games ────────────────────
    final gamesTable = alias(db.games, 'g');

    final query = select(gameMoves).join([
      innerJoin(
        gameMoveAnnotations,
        gameMoveAnnotations.gameId.equalsExp(gameMoves.gameId) &
            gameMoveAnnotations.moveNumber.equalsExp(gameMoves.moveNumber) &
            gameMoveAnnotations.halfMove.equalsExp(gameMoves.halfMove),
      ),
      innerJoin(gamesTable, gamesTable.id.equalsExp(gameMoves.gameId)),
    ])..where(_hasTagIn(null)); // only analyzed errors

    if (reviewedPredicate != null) query.where(reviewedPredicate);
    final tagsPredicate = _tagsPredicate(tags);
    if (tagsPredicate != null) query.where(tagsPredicate);
    if (phasePredicate != null) query.where(phasePredicate);

    // ── ECO predicate ────────────────────────────────────────────────────────
    // A null openingEco always passes (unenriched games aren't hidden by an
    // opening filter), mirroring the equivalent in-memory predicate used by
    // the blunder review screen.
    if (ecoSuperGroup.isNotEmpty) {
      final isNull = gamesTable.openingEco.isNull();
      var ecoPredicate = isNull | gamesTable.openingEco.like('$ecoSuperGroup%');
      if (ecoGroup.isNotEmpty) {
        ecoPredicate =
            isNull |
            (gamesTable.openingEco.like('$ecoSuperGroup%') &
                gamesTable.openingEco.like('$ecoGroup%'));
      }
      query.where(ecoPredicate);
    }

    if (dateFromMs != null) {
      query.where(gamesTable.createdAt.isBiggerOrEqualValue(dateFromMs));
    }
    if (dateToMs != null) {
      final toExclusiveMs = dateToMs + const Duration(days: 1).inMilliseconds;
      query.where(gamesTable.createdAt.isSmallerThanValue(toExclusiveMs));
    }

    // ── Ordering ─────────────────────────────────────────────────────────────
    switch (sortOrder) {
      case BlunderTrainerSortOrder.byDifficulty:
        query.orderBy([
          OrderingTerm(
            expression: gameMoveAnnotations.failRatio,
            mode: OrderingMode.desc,
          ),
        ]);
      case BlunderTrainerSortOrder.random:
        query.orderBy([
          OrderingTerm(expression: FunctionCallExpression('RANDOM', [])),
        ]);
    }

    query.limit(limit);

    final rows = await query.get();
    return rows.map((row) {
      final moveDTO = row.readTable(gameMoves);
      final annotationDTO = row.readTableOrNull(gameMoveAnnotations);
      return (moveDTO, annotationDTO);
    }).toList();
  }
  // ---------------------------------------------------------------------------
  // getNonErrorMovesForTrainingRandom
  // ---------------------------------------------------------------------------

  /// Returns a random sample of the USER's own moves that are NOT annotated
  /// as errors.
  ///
  /// These positions are mixed 50/50 with error positions during a training
  /// session so the user must genuinely discriminate between good and bad
  /// moves, rather than assuming every shown position is an error.
  ///
  /// ## Filtering rules
  ///
  /// - `isBlunder = false` AND `isLostOpportunity = false` (correct moves).
  /// - `moveNumber >= [minMoveNumber]` to exclude opening theory positions
  ///   (default [kMinMoveNumberForNonError] = 15).
  /// - `fenBefore IS NOT NULL` — positions without a stored FEN cannot be
  ///   rendered on the training board.
  /// - **User-only**: the move must have been played by the user, determined
  ///   via [GameAnnotations.userIsWhite] joined on `gameId`:
  ///   - `userIsWhite = true`  AND `halfMove = 0` (White's move), OR
  ///   - `userIsWhite = false` AND `halfMove = 1` (Black's move).
  ///
  ///   This mirrors [GameMove.isUserMove], applied at the SQL level so the
  ///   random sample is drawn only from eligible rows (sampling first and
  ///   filtering in Dart would bias the 50/50 mix toward fewer non-error
  ///   positions than intended).
  ///
  /// Results are ordered randomly (`ORDER BY RANDOM()`) and capped at [limit].
  ///
  /// ## Parameters
  ///
  /// - [limit]         : Maximum number of rows to return.
  /// - [minMoveNumber] : Minimum full-move number (default 15).
  Future<List<(GameMoveDTO, GameMoveAnnotationDTO?)>>
  getNonErrorMovesForTrainingRandom({
    required int limit,
    int minMoveNumber = kMinMoveNumberForNonError,
  }) async {
    // Join with GameAnnotations to access userIsWhite. Accessed via `db.`
    // (AppDatabase) rather than this DAO's own table accessors, since
    // GameAnnotations belongs to GamesDao's table set.
    final query =
        select(gameMoves).join([
            innerJoin(
              gameMoveAnnotations,
              gameMoveAnnotations.gameId.equalsExp(gameMoves.gameId) &
                  gameMoveAnnotations.moveNumber.equalsExp(
                    gameMoves.moveNumber,
                  ) &
                  gameMoveAnnotations.halfMove.equalsExp(gameMoves.halfMove),
            ),
            innerJoin(
              db.gameAnnotations,
              db.gameAnnotations.gameId.equalsExp(gameMoves.gameId),
            ),
          ])
          ..where(
            // Correct moves only (not annotated as an error).

            _hasTagIn(null).not() &
                // Exclude opening theory.
                gameMoves.moveNumber.isBiggerOrEqualValue(minMoveNumber) &
                // FEN required to render the board.
                gameMoves.fenBefore.isNotNull() &
                // User-only: White's moves when the user played White, Black's
                // moves when the user played Black.
                ((db.gameAnnotations.userIsWhite.equals(true) &
                        gameMoves.halfMove.equals(0)) |
                    (db.gameAnnotations.userIsWhite.equals(false) &
                        gameMoves.halfMove.equals(1))),
          )
          ..orderBy([
            OrderingTerm(expression: FunctionCallExpression('RANDOM', [])),
          ])
          ..limit(limit);

    final rows = await query.get();
    return rows.map((row) {
      final moveDTO = row.readTable(gameMoves);
      final annotationDTO = row.readTableOrNull(gameMoveAnnotations);
      return (moveDTO, annotationDTO);
    }).toList();
  }

  Future<void> incrementAnnotationStats(
    String gameId,
    int moveNumber,
    int halfMove, {
    required bool isCorrect,
  }) async {
    final affectedRows = await customUpdate(
      '''
    UPDATE game_move_annotations
    SET times_seen    = times_seen + 1,
        times_correct = times_correct + @isCorrectInt,
        fail_ratio    = CAST((times_seen + 1 - (times_correct + @isCorrectInt)) AS REAL)
                        / (times_seen + 1)
    WHERE game_id    = @gameId
      AND move_number = @moveNumber
      AND half_move   = @halfMove
    ''',
      variables: [
        Variable.withInt(isCorrect ? 1 : 0), // @isCorrectInt (una sola vez)
        Variable.withString(gameId), // @gameId
        Variable.withInt(moveNumber), // @moveNumber
        Variable.withInt(halfMove), // @halfMove
      ],
      updates: {gameMoveAnnotations},
    );

    if (affectedRows == 0) {
      throw Exception(
        'No annotation found for gameId=$gameId, moveNumber=$moveNumber, halfMove=$halfMove',
      );
    }
  }

  Future<List<String>> getFensWithoutStatsForGame(String gameId) async {
    // 1. Get all FENs of the game
    final moveQuery = select(gameMoves)
      ..where((tbl) => tbl.gameId.equals(gameId))
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.moveNumber)]);

    final moveRows = await moveQuery.get();
    final allFens = moveRows
        .map((row) => row.fenBefore)
        .where((fen) => fen != null && fen.isNotEmpty)
        .cast<String>()
        .toList();

    if (allFens.isEmpty) return [];

    // 2. Check which FENs have stats
    final statsQuery = select(openingMoveStats)
      ..where((tbl) => tbl.fen.isIn(allFens));

    final statsRows = await statsQuery.get();
    final fensWithStats = statsRows.map((row) => row.fen).toSet();

    // 3. Return only the FENs without stats (in game order)
    return allFens.where((fen) => !fensWithStats.contains(fen)).toList();
  }
  // ── Tags ────────────────────────────────────────────────────────────────

  /// Returns every tag of the games in [gameIds].
  Future<List<GameMoveTagDTO>> getTagsForGames(Set<String> gameIds) =>
      (select(gameMoveTags)..where((t) => t.gameId.isIn(gameIds))).get();

  /// Replaces all the tags of [gameId] with [tags] atomically, so a
  /// reclassification never leaves stale tags behind.
  Future<void> replaceTagsForGame(
    String gameId,
    List<GameMoveTagsCompanion> tags,
  ) {
    return db.transaction(() async {
      await (delete(gameMoveTags)..where((t) => t.gameId.equals(gameId))).go();
      await batch((b) => b.insertAll(gameMoveTags, tags));
    });
  }

  /// SQL predicate: the annotated move has at least one tag in [tags]
  /// (any tag when [tags] is null). Correlated with [gameMoveAnnotations],
  /// which every query using it includes.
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

  /// SQL predicate for a user selection: within a category the tags are
  /// OR-ed, across categories they are AND-ed. Null when nothing is selected.
  Expression<bool>? _tagsPredicate(Set<MoveTag> selected) {
    final predicates = selected.byCategory.values.map(_hasTagIn);
    return predicates.isEmpty ? null : predicates.reduce((a, b) => a & b);
  }
}
