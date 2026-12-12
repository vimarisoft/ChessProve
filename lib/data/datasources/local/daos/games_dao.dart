// ---------------------------------------------------------------------------
// games_dao.dart
//
// Data Access Object for game-related DB operations (Games + GameAnnotations).
//
// NEW METHOD: getByIds(Set<String> ids)
//   Added to support the repository-level enrichment pattern where
//   GameMoves are loaded first, then their parent Games are fetched in a
//   single batch query to avoid the N+1 problem.
// ---------------------------------------------------------------------------

import 'package:drift/drift.dart';
import 'package:chess_prove/data/datasources/local/tables/game_move_annotations.dart';
import 'package:chess_prove/data/datasources/local/tables/game_move_tags.dart';
import 'package:chess_prove/data/datasources/local/tables/game_moves.dart';

import '../database/database.dart';
import '../tables/games.dart';
import '../tables/game_annotations.dart';

part 'games_dao.g.dart';

/// Data Access Object for game and game-annotation persistence.
@DriftAccessor(
  tables: [
    Games,
    GameAnnotations,
    GameMoves,
    GameMoveAnnotations,
    GameMoveTags,
  ],
)
class GamesDao extends DatabaseAccessor<AppDatabase> with _$GamesDaoMixin {
  GamesDao(super.db);

  /// Inserts or updates a Lichess game row.
  Future<void> upsertLichessGame(GamesCompanion game) {
    return into(games).insertOnConflictUpdate(game);
  }

  /// Inserts or updates a game annotation (metadata) row.
  Future<void> upsertMetadata(GameAnnotationsCompanion metadata) {
    return into(gameAnnotations).insertOnConflictUpdate(metadata);
  }

  /// Returns the annotation for [gameId], or null if none exists.
  Future<GameAnnotationDTO?> getMetadata(String gameId) {
    return (select(
      gameAnnotations,
    )..where((t) => t.gameId.equals(gameId))).getSingleOrNull();
  }

  /// Marks a game as reviewed and records the review timestamp.
  Future<void> markAsReviewed(String gameId) {
    return (update(
      gameAnnotations,
    )..where((t) => t.gameId.equals(gameId))).write(
      GameAnnotationsCompanion(
        reviewed: const Value(true),
        reviewDate: Value(DateTime.now()),
      ),
    );
  }

  /// Marks a game as reviewed and records the review timestamp.
  Future<void> markAsOpeningStatsRetrieved(String gameId) {
    return (update(
      gameAnnotations,
    )..where((t) => t.gameId.equals(gameId))).write(
      GameAnnotationsCompanion(openingStatsRetrieved: const Value(true)),
    );
  }

  /// Toggles the favorite flag for [gameId].
  Future<void> toggleFavorite(String gameId) async {
    final current = await getMetadata(gameId);
    if (current != null) {
      await (update(gameAnnotations)..where((t) => t.gameId.equals(gameId)))
          .write(GameAnnotationsCompanion(favorite: Value(!current.favorite)));
    }
  }

  /// Deletes every game row (useful before a full re-sync).
  Future<void> deleteAllGames() async {
    await delete(games).go();
  }

  /// Returns the [GameDTO] for [gameId], or null if not found.
  Future<GameDTO?> getGameById(String gameId) {
    return (select(games)..where((t) => t.id.equals(gameId))).getSingleOrNull();
  }

  /// Returns [gameId] joined with its optional annotation, or null if the
  /// game doesn't exist.
  Future<(GameDTO, GameAnnotationDTO?)?> getGameByIdWithAnnotations(
    String gameId,
  ) async {
    final query = select(games).join([
      leftOuterJoin(
        gameAnnotations,
        gameAnnotations.gameId.equalsExp(games.id),
      ),
    ])..where(games.id.equals(gameId));

    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return (row.readTable(games), row.readTableOrNull(gameAnnotations));
  }

  /// Returns all stored games (no annotations).
  Future<List<GameDTO>> getAllGames() {
    return select(games).get();
  }

  /// Returns all games joined with their annotations (left join → annotation
  /// may be null for games that have never been annotated).
  Future<List<(GameDTO, GameAnnotationDTO?)>>
  getAllGamesWithAnnotations() async {
    final query = select(games).join([
      leftOuterJoin(
        gameAnnotations,
        gameAnnotations.gameId.equalsExp(games.id),
      ),
    ]);

    final rows = await query.get();
    return rows
        .map(
          (row) => (row.readTable(games), row.readTableOrNull(gameAnnotations)),
        )
        .toList();
  }

  // ---------------------------------------------------------------------------
  // NEW — batch lookup by multiple IDs, joined with annotations
  // ---------------------------------------------------------------------------

  /// Returns [GameDTO]s for every id in [ids], left-joined with their
  /// [GameAnnotationDTO] (null when a game has never been annotated).
  ///
  /// Combines the batch-filtering approach of [getByIds] with the join
  /// strategy of [getAllGamesWithAnnotations]: a single SQL query avoids the
  /// N+1 problem while still resolving the optional 1:1 annotation.
  Future<List<(GameDTO, GameAnnotationDTO?)>> getByIdsWithAnnotations(
    Set<String> ids,
  ) async {
    if (ids.isEmpty) return Future.value([]);

    // With joins, filtering is applied on the JoinedSelectStatement rather
    // than on the base SimpleSelectStatement, so `where` is chained after `join`.
    final query = select(games).join([
      leftOuterJoin(
        gameAnnotations,
        gameAnnotations.gameId.equalsExp(games.id),
      ),
    ])..where(games.id.isIn(ids));

    final rows = await query.get();
    return rows
        .map(
          (row) => (row.readTable(games), row.readTableOrNull(gameAnnotations)),
        )
        .toList();
  }

  /// Returns the game + annotation for a single [gameId], or null.
  Future<(GameDTO, GameAnnotationDTO?)?> getGameWithAnnotationsById(
    String gameId,
  ) async {
    final query = select(games).join([
      leftOuterJoin(
        gameAnnotations,
        gameAnnotations.gameId.equalsExp(games.id),
      ),
    ])..where(games.id.equals(gameId));

    final row = await query.getSingleOrNull();
    if (row == null) return null;

    return (row.readTable(games), row.readTableOrNull(gameAnnotations));
  }

  /// Reactive stream of all games with their annotations.
  Stream<List<(GameDTO, GameAnnotationDTO?)>> watchGamesWithAnnotations() {
    final query = select(games).join([
      leftOuterJoin(
        gameAnnotations,
        gameAnnotations.gameId.equalsExp(games.id),
      ),
    ])..orderBy([OrderingTerm.desc(games.createdAt)]);
    return query
        .map(
          (row) => (row.readTable(games), row.readTableOrNull(gameAnnotations)),
        )
        .watch();
  }

  /// Atomically upserts a game and (optionally) its annotation in a single
  /// transaction.
  Future<void> upsertGameWithAnnotations(
    GamesCompanion gameCompanion,
    GameAnnotationsCompanion? gameAnnotationCompanion,
  ) async {
    await db.transaction(() async {
      await db.into(db.games).insertOnConflictUpdate(gameCompanion);
      if (gameAnnotationCompanion != null) {
        await db
            .into(db.gameAnnotations)
            .insertOnConflictUpdate(gameAnnotationCompanion);
      }
    });
  }

  /// Returns all games that contain at least one move with [fen] as the
  /// position before the move, left-joined with their optional annotation,
  /// ordered by most recent first.
  Future<List<(GameDTO, GameAnnotationDTO?)>> getGamesContainingFen(
    String fen,
  ) async {
    final query =
        select(db.games).join([
            leftOuterJoin(
              db.gameAnnotations,
              db.gameAnnotations.gameId.equalsExp(db.games.id),
            ),
          ])
          ..where(
            db.games.id.isInQuery(
              selectOnly(db.gameMoves, distinct: true)
                ..addColumns([db.gameMoves.gameId])
                ..where(db.gameMoves.fenBefore.equals(fen)),
            ),
          )
          ..orderBy([OrderingTerm.desc(db.games.createdAt)]);

    final rows = await query.get();
    return rows
        .map(
          (row) => (
            row.readTable(db.games),
            row.readTableOrNull(db.gameAnnotations),
          ),
        )
        .toList();
  }

  // ---------------------------------------------------------------------------
  // User‑centric game queries
  // ---------------------------------------------------------------------------

  /// Returns a set of game IDs where the given [username] participated
  /// (either as white or black).
  ///
  /// This is used to quickly check which games from the Lichess index are
  /// already stored locally, avoiding duplicate imports.
  Future<Set<String>> getGameIdsForUser(String username) {
    // Drift's selectOnly is more efficient when we only need the ID column.
    final query = selectOnly(games)
      ..addColumns([games.id])
      ..where(
        games.whiteName.equals(username) | games.blackName.equals(username),
      );

    // The ID is non-null in the schema, so we can safely cast to String.
    return query
        .map((row) => row.read(games.id)!)
        .get()
        .then((list) => list.toSet());
  }

  /// Returns games where [username] participated, ordered by creation date.
  ///
  /// - [limit] optional maximum number of games to return.
  /// - [orderByNewest] if `true` (default), newest games first; otherwise
  ///   oldest first.
  ///
  /// Used to determine the timestamp boundaries of the local game collection.
  Future<List<GameDTO>> getGamesForUser(
    String username, {
    int? limit,
    bool orderByNewest = true,
  }) {
    // Build the WHERE condition using a callback that returns an Expression<bool>.
    Expression<bool> whereCallback($GamesTable tbl) =>
        tbl.whiteName.equals(username) | tbl.blackName.equals(username);

    final query = select(games)..where(whereCallback);

    // Apply ordering.
    if (orderByNewest) {
      query.orderBy([
        (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
      ]);
    } else {
      query.orderBy([
        (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.asc),
      ]);
    }

    if (limit != null) {
      query.limit(limit);
    }
    return query.get();
  }

  // ---------------------------------------------------------------------------
  // deleteGameWithAllRelatedData
  // ---------------------------------------------------------------------------

  /// Deletes a game and all its related data atomically:
  /// - games
  /// - game_annotations
  /// - game_moves
  /// - game_move_annotations
  ///
  /// [gameId] ID of the game to delete.
  ///
  /// Throws an exception if the game does not exist.
  Future<void> deleteGameWithAllRelatedData(String gameId) async {
    // First, verify that the game exists

    final gameExists = await (select(
      games,
    )..where((t) => t.id.equals(gameId))).getSingleOrNull();

    if (gameExists == null) {
      throw Exception('Game not found with ID: $gameId');
    }

    await db.transaction(() async {
      // 0. Classification tags reference the move annotations.
      await (delete(gameMoveTags)..where((t) => t.gameId.equals(gameId))).go();
      // 1. Delete move annotations (game_move_annotations)
      await (delete(
        gameMoveAnnotations,
      )..where((t) => t.gameId.equals(gameId))).go();

      // 2. Delete moves (game_moves)
      await (delete(gameMoves)..where((t) => t.gameId.equals(gameId))).go();

      // 3. Delete the game annotation (game_annotations)
      await (delete(
        gameAnnotations,
      )..where((t) => t.gameId.equals(gameId))).go();

      // 4. Delete the game (games)
      await (delete(games)..where((t) => t.id.equals(gameId))).go();
    });
  }

  Future<List<String>> getAllGameIdsWithNoOpeningStats() async {
    final query = select(games).join([
      leftOuterJoin(
        gameAnnotations,
        gameAnnotations.gameId.equalsExp(games.id),
      ),
    ]);

    // Filter: no annotation, or openingStatsRetrieved = false
    query.where(
      gameAnnotations.openingStatsRetrieved.equals(false) |
          gameAnnotations.gameId.isNull(),
    );

    // Sort by creation date (uses the base table 'games')
    query.orderBy([OrderingTerm.asc(games.createdAt)]);

    final rows = await query.get();
    return rows.map((row) => row.readTable(games).id).toList();
  }
}
