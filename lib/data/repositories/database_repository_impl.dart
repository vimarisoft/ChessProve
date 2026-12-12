// data/repositories/database_repository_impl.dart
//
// Concrete implementation of [DatabaseRepository] backed by Drift (SQLite).
//
// ENRICHMENT PATTERN
// ------------------
// Some use-cases need cross-entity data on a single screen, e.g. a blunder
// list that shows the game's creation date alongside each move.
//
// The solution used here:
//   1. The DAO returns only what belongs to its own table(s).
//   2. The REPOSITORY is the orchestration layer: it calls two DAOs,
//      builds an id→GameDTO map (single batch query, no N+1), and passes
//      each GameDTO to the mapper so it becomes the transient `game` field
//      on the domain [GameMove].
//   3. The domain entity [GameMove] exposes `Game? game` as a nullable,
//      non-persisted field (see entity file).
//   4. [toCompanion()] in the mapper deliberately omits `game`, so it is
//      never written to the database.

import 'dart:convert';

import 'package:chess_prove/data/datasources/local/daos/fen_opening_info_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/game_moves_dao.dart';

import 'package:chess_prove/data/datasources/local/daos/games_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/opening_improvement_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/opening_move_stats_dao.dart';
import 'package:chess_prove/data/datasources/local/daos/opening_position_annotations_dao.dart';
import 'package:chess_prove/data/mappers/fen_opening_info_mappers.dart';
import 'package:chess_prove/data/mappers/game_mappers.dart';
import 'package:chess_prove/data/mappers/game_move_mappers.dart';
import 'package:chess_prove/data/mappers/opening_improvement_move_mappers.dart';
import 'package:chess_prove/data/mappers/opening_move_stat_mappers.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/entities/fen_opening_info.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';

import 'package:chess_prove/domain/entities/opening_improvement_move.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/domain/entities/opening_position_annotation.dart';
import 'package:chess_prove/domain/repositories/database_repository.dart';
import 'package:drift/drift.dart';
import 'package:chess_prove/data/datasources/local/database/database.dart';
import 'package:chess_prove/domain/repositories/lichess_api_repository.dart';

import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_state.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_constants.dart';
import '../../domain/entities/game.dart';
import '../../domain/entities/game_annotation.dart';

class DatabaseRepositoryImpl implements DatabaseRepository {
  final GamesDao _gamesDao;
  final GameMovesDao _gameMovesDao;
  final OpeningMoveStatsDao _openingMoveStatsDao;
  final OpeningImprovementDao _openingImprovementDao;
  final OpeningPositionAnnotationsDao _openingPositionAnnotationsDao;
  final FenOpeningInfoDao _fenOpeningInfoDao;

  final LichessApiRepository _lichessApiRepository;

  DatabaseRepositoryImpl({
    required AppDatabase database,
    required GamesDao gamesDao,
    required GameMovesDao gameMovesDao,
    required OpeningMoveStatsDao openingMoveStatsDao,
    required OpeningImprovementDao openingImprovementDao,
    required OpeningPositionAnnotationsDao openingPositionAnnotationsDao,
    required FenOpeningInfoDao fenOpeningInfoDao,
    required LichessApiRepository lichessApiRepository,
  }) : _lichessApiRepository = lichessApiRepository,
       _fenOpeningInfoDao = fenOpeningInfoDao,
       _openingPositionAnnotationsDao = openingPositionAnnotationsDao,
       _openingImprovementDao = openingImprovementDao,
       _openingMoveStatsDao = openingMoveStatsDao,
       _gameMovesDao = gameMovesDao,
       _gamesDao = gamesDao;

  // ── Game annotation helpers ───────────────────────────────────────────────

  @override
  Future<void> markAsReviewed(String gameId) async {
    await _gamesDao.markAsReviewed(gameId);
  }

  @override
  Future<void> markAsOpeningStatsRetrieved(String gameId) async {
    await _gamesDao.markAsOpeningStatsRetrieved(gameId);
  }

  @override
  Future<void> toggleFavorite(String gameId) async {
    await _gamesDao.toggleFavorite(gameId);
  }

  // ── Game CRUD ─────────────────────────────────────────────────────────────

  @override
  Future<void> saveGame(Game game) async {
    await _gamesDao.upsertGameWithAnnotations(
      game.toCompanion(),
      game.annotation?.toCompanion(),
    );
  }

  @override
  Future<Game?> getGameById(String gameId) async {
    final dtos = await _gamesDao.getGameWithAnnotationsById(gameId);
    if (dtos == null) return null;
    final (gameDTO, gameAnnotationDTO) = dtos;
    return gameDTO.toDomain().withAnnotations(gameAnnotationDTO?.toDomain());
  }

  @override
  Future<List<Game>> getGamesContainingFen(String fen) async {
    final rows = await _gamesDao.getGamesContainingFen(fen);
    return rows
        .map((row) => row.$1.toDomain().withAnnotations(row.$2?.toDomain()))
        .toList();
  }

  @override
  Future<void> saveGameAnnotation(GameAnnotation gameAnnotation) async {
    await _gamesDao.upsertMetadata(gameAnnotation.toCompanion());
  }

  @override
  Future<GameAnnotation?> getMetadata(String gameId) async {
    final table = await _gamesDao.getMetadata(gameId);
    if (table == null) return null;
    return GameAnnotation(
      gameId: table.gameId,
      reviewed: table.reviewed,
      openingStatsRetrieved: table.openingStatsRetrieved,
      favorite: table.favorite,
      reviewDate: table.reviewDate,
      notes: table.notes,
      userId: table.userId,
      userIsWhite: table.userIsWhite,
      userNameAtTime: table.userNameAtTime,
    );
  }

  // ── GameMove queries ──────────────────────────────────────────────────────

  @override
  Future<List<GameMove>> getGameMoves(String gameId) async {
    final gameRow = await _gamesDao.getGameByIdWithAnnotations(gameId);
    if (gameRow == null) return [];

    final (gameDto, gameAnnotationDto) = gameRow;
    final game = gameDto.toDomain().withAnnotations(
      gameAnnotationDto?.toDomain(),
    );

    final dtos = await _gameMovesDao.getMovesWithAnnotations(gameId);

    final moves = dtos.map((dto) {
      final (gameMoveDTO, gameMoveAnnotationDTO) = dto;
      return gameMoveDTO
          .toDomain()
          .withAnnotations(gameMoveAnnotationDTO?.toDomain())
          .withGame(game);
    }).toList();

    return _withTags(moves);
  }

  @override
  Stream<List<GameMove>> watchGameMoves(String gameId) async* {
    // Game + annotation fetched once, outside the stream (game metadata
    // doesn't change while watching its moves).
    final gameRow = await _gamesDao.getGameByIdWithAnnotations(gameId);
    if (gameRow == null) {
      yield* Stream.empty();
      return;
    }

    final (gameDto, gameAnnotationDto) = gameRow;
    final game = gameDto.toDomain().withAnnotations(
      gameAnnotationDto?.toDomain(),
    );

    yield* _gameMovesDao.watchMovesWithAnnotations(gameId).asyncMap((tuples) {
      final moves = tuples.map((tuple) {
        final (moveDTO, annotationDTO) = tuple;
        return moveDTO
            .toDomain()
            .withAnnotations(annotationDTO?.toDomain())
            .withGame(game);
      }).toList();
      return _withTags(moves);
    });
  }

  @override
  Future<void> setMoveReviewed(
    String gameId,
    int moveNumber,
    int halfMove,
    bool reviewed,
  ) async {
    await _gameMovesDao.upsertAnnotation(
      GameMoveAnnotationsCompanion(
        gameId: Value(gameId),
        moveNumber: Value(moveNumber),
        halfMove: Value(halfMove),
        reviewed: Value(reviewed),
      ),
    );
  }

  @override
  Stream<Set<GameMoveKey>> watchReviewedMoveKeys() {
    return _gameMovesDao.watchReviewedAnnotations().map(
      (rows) => {
        for (final row in rows)
          (
            gameId: row.gameId,
            moveNumber: row.moveNumber,
            halfMove: row.halfMove,
          ),
      },
    );
  }

  // ── Enriched query — blunders & lost opportunities ────────────────────────

  @override
  Future<List<GameMove>> getBlunderAndOpportunityMoves() async {
    final dtos = await _gameMovesDao.getAllBlunderAndLostOpportunityMoves();
    final gameIds = dtos.map((row) => row.$1.gameId).toSet();
    // Single query: games + their optional annotation, keyed by id for O(1) lookup.
    final gameRows = await _gamesDao.getByIdsWithAnnotations(gameIds);
    final gameMap = {for (final row in gameRows) row.$1.id: row};

    final moves = dtos.map((dto) {
      final (gameMoveDTO, gameMoveAnnotationDTO) = dto;
      final gameRow = gameMap[gameMoveDTO.gameId];
      final gameDto = gameRow?.$1;
      final gameAnnotationDto = gameRow?.$2;
      return gameMoveDTO
          .toDomain()
          .withAnnotations(gameMoveAnnotationDTO?.toDomain())
          .withGame(
            gameDto?.toDomain().withAnnotations(gameAnnotationDto?.toDomain()),
          );
    }).toList();

    return _withTags(moves);
  }

  // ── Game list queries ─────────────────────────────────────────────────────

  @override
  Future<List<Game>> getLocalGames() async {
    final dtos = await _gamesDao.getAllGamesWithAnnotations();
    return dtos.map((dto) {
      final (gameDTO, annotationDTO) = dto;
      return gameDTO.toDomain().withAnnotations(annotationDTO?.toDomain());
    }).toList();
  }

  @override
  Stream<List<Game>> watchLocalGames() {
    return _gamesDao.watchGamesWithAnnotations().map(
      (rows) => rows.map((row) {
        final (gameDTO, annotationDTO) = row;
        return gameDTO.toDomain().withAnnotations(annotationDTO?.toDomain());
      }).toList(),
    );
  }

  // ── Opening stats ─────────────────────────────────────────────────────────

  @override
  Future<void> saveStats(List<OpeningMoveStat> stats) async {
    final companions = stats.map((s) => s.toCompanion()).toList();
    await _openingMoveStatsDao.upsertStats(companions);
  }

  @override
  Future<List<OpeningMoveStat>> getLocalByFen(String fen) async {
    final dtos = await _openingMoveStatsDao.getByFen(fen);
    return dtos.toDomain();
  }

  @override
  Future<List<OpeningMoveStat>> getLocalByFenAndFilters({
    required String fen,
    String filterVariant = 'standard',
    String? filterSpeed,
    List<String>? filterRatings,
    String? filterSince,
  }) async {
    final dtos = await _openingMoveStatsDao.getByFenAndFilters(
      fen: fen,
      filterVariant: filterVariant,
      filterSpeed: filterSpeed,
      filterRatings: filterRatings != null ? jsonEncode(filterRatings) : null,
      filterSince: filterSince,
    );
    return dtos.toDomain();
  }

  @override
  Future<OpeningMoveStat?> getLocalByFenAndMove({
    required String fen,
    required String moveUci,
    String filterVariant = 'standard',
    String? filterSpeed,
    List<String>? filterRatings,
    String? filterSince,
  }) async {
    final dto = await _openingMoveStatsDao.getByFenAndMove(
      fen: fen,
      moveUci: moveUci,
      filterVariant: filterVariant,
      filterSpeed: filterSpeed,
      filterRatings: filterRatings != null ? jsonEncode(filterRatings) : null,
      filterSince: filterSince,
    );
    return dto?.toDomain();
  }

  @override
  Stream<List<OpeningMoveStat>> watchByFen(String fen) {
    return _openingMoveStatsDao.watchByFen(fen).map((dtos) => dtos.toDomain());
  }

  // ── Opening improvements ──────────────────────────────────────────────────

  @override
  Future<List<OpeningImprovementMove>> getImprovementMoves({
    required String speed,
    required bool sortByOccurrences,
    required int page,
    String ecoSuperGroup = '',
    String ecoGroup = '',
    int minFrequency = minFreqInOpeningStats,
    String userColor = '',
    int minOccurrences = 1,
    String gameId = '',
  }) async {
    final rows = await _openingImprovementDao.getImprovementMoves(
      speed: speed,
      sortByOccurrences: sortByOccurrences,
      page: page,
      ecoSuperGroup: ecoSuperGroup,
      ecoGroup: ecoGroup,
      minFrequency: minFrequency,
      userColor: userColor,
      minOccurrences: minOccurrences,

      gameId: gameId,
    );
    return rows.map((row) => row.toDomain()).toList();
  }

  @override
  Future<List<OpeningMoveStat>> getStats({
    required String fen,
    List<String>? ratings,
    String? since,
    String? speed,
  }) async {
    //TODO add real filters
    final cached = await _openingMoveStatsDao.getByFenAndFilters(fen: fen);
    if (cached.isNotEmpty) return cached.toDomain();

    final fetched = await _lichessApiRepository.getOpeningStats(fen: fen);
    if (fetched.isEmpty) return [];

    await _openingMoveStatsDao.upsertStats(
      fetched.map((e) => e.toCompanion()).toList(),
    );

    return fetched;
  }

  // ── FEN opening info ──────────────────────────────────────────────────────

  @override
  Future<void> saveFenOpeningInfo(FenOpeningInfo info) async {
    await _fenOpeningInfoDao.upsertInfo(info.toCompanion());
  }

  @override
  Future<void> saveFenOpeningInfos(List<FenOpeningInfo> infos) async {
    await _fenOpeningInfoDao.upsertInfos(
      infos.map((i) => i.toCompanion()).toList(),
    );
  }

  @override
  Future<FenOpeningInfo?> getFenOpeningInfo(String fen) async {
    final dto = await _fenOpeningInfoDao.getByFen(fen);
    return dto?.toDomain();
  }

  // ── Opening position annotations ──────────────────────────────────────────

  @override
  Future<OpeningPositionAnnotation?> getOpeningPositionAnnotation(String fen) =>
      _openingPositionAnnotationsDao.getByFen(fen);

  @override
  Future<void> recordOpeningResult({
    required String fen,
    required bool wasCorrect,
  }) => _openingPositionAnnotationsDao.recordResult(
    fen: fen,
    wasCorrect: wasCorrect,
  );

  // ── User‑centric game queries ─────────────────────────────────────────────

  @override
  Future<Set<String>> getGameIdsForUser(String username) async {
    return await _gamesDao.getGameIdsForUser(username);
  }

  @override
  Future<List<Game>> getGamesForUser(
    String username, {
    int? limit,
    bool orderByNewest = true,
  }) async {
    final dtos = await _gamesDao.getGamesForUser(
      username,
      limit: limit,
      orderByNewest: orderByNewest,
    );
    // Convert DTOs to domain entities. Annotations are not needed for
    // timestamp lookups, so we skip them to keep it lightweight.
    return dtos.map((dto) => dto.toDomain()).toList();
  }

  /// Returns a sample of annotated error moves (blunders and/or missed
  /// opportunities) that match [criteria].
  ///
  /// ## Mapping from domain criteria to DAO parameters
  ///
  /// Unpacks [BlunderTrainerCriteria.common] — the predicates shared with the
  /// blunder review screen — directly into the DAO's parameters:
  ///
  /// - [BlunderCommonCriteria.type] → `includeBlunders` / `includeOpportunities`.
  /// - [BlunderCommonCriteria.hangingPieceTypes], [phases], [ecoSuperGroup],
  ///   [ecoGroup] → passed through unchanged, the DAO understands the same
  ///   domain types.
  /// - [BlunderCommonCriteria.dateFrom] / [dateTo] → milliseconds since epoch.
  /// - [BlunderTrainerCriteria.sortOrder] / [errorCount] → passed directly,
  ///   these have no review-side equivalent.
  ///
  /// ## Enrichment
  ///
  /// Unchanged: the DAO returns raw move DTOs, enriched here by batch-loading
  /// each move's parent [Game] (with its annotation) in a single joined query.

  @override
  Future<List<GameMove>> getErrorMovesForTraining({
    required BlunderTrainerCriteria criteria,
  }) async {
    final common = criteria.common;

    final dtos = await _gameMovesDao.getErrorMovesForTraining(
      limit: criteria.errorCount,
      reviewedFilter: common.reviewedFilter,
      sortOrder: criteria.sortOrder,
      tags: common.tags,
      phases: common.phases,
      ecoSuperGroup: common.ecoSuperGroup,
      ecoGroup: common.ecoGroup,
      dateFromMs: common.dateFrom?.millisecondsSinceEpoch,
      dateToMs: common.dateTo?.millisecondsSinceEpoch,
    );

    // ── Batch-load parent games + annotations in a single query ──────────
    final gameIds = dtos.map((row) => row.$1.gameId).toSet();
    final gameRows = await _gamesDao.getByIdsWithAnnotations(gameIds);
    final gameMap = {for (final row in gameRows) row.$1.id: row};

    final moves = dtos.map((dto) {
      final (gameMoveDTO, gameMoveAnnotationDTO) = dto;
      final gameRow = gameMap[gameMoveDTO.gameId];
      final gameDto = gameRow?.$1;
      final gameAnnotationDto = gameRow?.$2;
      return gameMoveDTO
          .toDomain()
          .withAnnotations(gameMoveAnnotationDTO?.toDomain())
          .withGame(
            gameDto?.toDomain().withAnnotations(gameAnnotationDto?.toDomain()),
          );
    }).toList();

    return _withTags(moves);
  }

  // ---------------------------------------------------------------------------
  // getNonErrorMovesForTraining
  // ---------------------------------------------------------------------------

  /// Returns a random sample of moves that are *not* flagged as errors,
  /// used as negative examples in training. Enrichment follows the same
  /// batch-join pattern as [getErrorMovesForTraining].
  @override
  Future<List<GameMove>> getNonErrorMovesForTraining({
    required int limit,
    int minMoveNumber = kMinMoveNumberForNonError,
  }) async {
    final dtos = await _gameMovesDao.getNonErrorMovesForTrainingRandom(
      limit: limit,
      minMoveNumber: minMoveNumber,
    );

    // ── Batch-load parent games + annotations in a single query ──────────
    final gameIds = dtos.map((row) => row.$1.gameId).toSet();
    final gameRows = await _gamesDao.getByIdsWithAnnotations(gameIds);
    final gameMap = {for (final row in gameRows) row.$1.id: row};

    return dtos.map((dto) {
      final (gameMoveDTO, gameMoveAnnotationDTO) = dto;
      final gameRow = gameMap[gameMoveDTO.gameId];
      final gameDto = gameRow?.$1;
      final gameAnnotationDto = gameRow?.$2;

      return gameMoveDTO
          .toDomain()
          .withAnnotations(gameMoveAnnotationDTO?.toDomain())
          .withGame(
            gameDto?.toDomain().withAnnotations(gameAnnotationDto?.toDomain()),
          );
    }).toList();
  }

  @override
  Future<void> incrementAnnotationStats(
    GameMove gm, {
    required bool isCorrect,
  }) {
    return _gameMovesDao.incrementAnnotationStats(
      gm.gameId,
      gm.moveNumber,
      gm.halfMove,
      isCorrect: isCorrect,
    );
  }

  /// writes all the data of a game, including post save info
  /// like opening stats from Lichess
  /// if something goes wrong (like too many request from the Lichess Api)
  /// All info is deleted.
  /// Does not use a Transaction, as  lichess api must be
  /// called slowly, Drift execution is sequential,and it will block database access until finished

  @override
  Future<void> saveFullGameData({
    required Game game,
    required GameAnnotation annotation,
    required List<GameMove> moves,
    required List<String> fensBefore,
    Future<void> Function()? postSave,
  }) async {
    try {
      // 1. Game and its annotation, atomically
      await saveGame(game.withAnnotations(annotation));
      // 2. Moves with default annotations
      await saveMovesWithDefaultAnnotations(moves);

      // 3. Additional action within the transaction (optional)
      if (postSave != null) {
        await postSave();
      }
    } catch (e) {
      await deleteFullGameData(game.id);
      rethrow;
    }
  }

  @override
  Future<void> deleteFullGameData(String gameId) async {
    await _gamesDao.deleteGameWithAllRelatedData(gameId);
  }

  @override
  Future<List<String>> getFensBeforeForGame(String gameId) async {
    final moves = await _gameMovesDao.getMovesWithAnnotations(gameId);
    final List<String> result = [];
    for (final dto in moves) {
      final fen = dto.$1.fenBefore;
      if (fen != null && fen.isNotEmpty) {
        result.add(fen);
      }
    }
    return result;
  }

  @override
  Future<List<String>> getFensWithoutStatsForGame(String gameId) async {
    return _gameMovesDao.getFensWithoutStatsForGame(gameId);
  }

  @override
  Future<List<String>> getAllGameIdsWithNoOpeningStats() async {
    return await _gamesDao.getAllGameIdsWithNoOpeningStats();
  }

  @override
  Future<void> saveGameTags(String gameId, List<GameMove> moves) {
    final rows = [
      for (final move in moves)
        for (final tag in move.gameMoveAnnotation?.tags ?? const <MoveTag>{})
          GameMoveTagsCompanion.insert(
            gameId: gameId,
            moveNumber: move.moveNumber,
            halfMove: move.halfMove,
            tag: tag,
          ),
    ];
    return _gameMovesDao.replaceTagsForGame(gameId, rows);
  }

  /// Loads the tags of every game in [moves] with a single extra query and
  /// attaches them to each move's annotation.
  Future<List<GameMove>> _withTags(List<GameMove> moves) async {
    final gameIds = {for (final move in moves) move.gameId};
    if (gameIds.isEmpty) return moves;

    final tagsByMove = <(String, int, int), Set<MoveTag>>{};
    for (final row in await _gameMovesDao.getTagsForGames(gameIds)) {
      (tagsByMove[(row.gameId, row.moveNumber, row.halfMove)] ??= {}).add(
        row.tag,
      );
    }

    return [
      for (final move in moves)
        if (move.gameMoveAnnotation case final annotation?)
          move.withAnnotations(
            annotation.copyWith(
              tags:
                  tagsByMove[(move.gameId, move.moveNumber, move.halfMove)] ??
                  const {},
            ),
          )
        else
          move,
    ];
  }

  @override
  Future<void> saveMovesWithDefaultAnnotations(List<GameMove> moves) async {
    final companions = moves.map((m) => m.toCompanion()).toList();
    await _gameMovesDao.upsertMovesWithDefaultAnnotations(companions);
  }

  @override
  Future<void> saveMoves(List<GameMove> moves) async {
    await _gameMovesDao.upsertMoves(
      moves.map((m) => m.toCompanion()).toList(),
      moves
          .where((m) => m.gameMoveAnnotation != null)
          .map((m) => m.toAnnotationCompanion())
          .toList(),
    );
  }
}
