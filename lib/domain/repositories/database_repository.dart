// domain/repositories/database_repository.dart

import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/entities/fen_opening_info.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_annotation.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/opening_improvement_move.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/domain/entities/opening_position_annotation.dart';

abstract class DatabaseRepository {
  // ── Games ──────────────────────────────────────────────────────────────────

  Future<void> saveGame(Game game);
  Future<void> saveMoves(List<GameMove> moves);
  Future<Game?> getGameById(String gameId);
  Future<List<GameMove>> getGameMoves(String gameId);
  Stream<List<GameMove>> watchGameMoves(String gameId);
  Future<List<Game>> getGamesContainingFen(String fen);
  Future<GameAnnotation?> getMetadata(String gameId);
  Future<List<Game>> getLocalGames();
  Future<void> saveGameAnnotation(GameAnnotation gameAnnotation);
  Stream<List<Game>> watchLocalGames();
  Future<void> markAsReviewed(String gameId);
  Future<void> markAsOpeningStatsRetrieved(String gameId);
  Future<void> toggleFavorite(String gameId);
  Future<void> saveMovesWithDefaultAnnotations(List<GameMove> moves);
  Future<void> setMoveReviewed(
    String gameId,
    int moveNumber,
    int halfMove,
    bool reviewed,
  );

  /// Emits the keys of every reviewed move, again on each change.
  Stream<Set<GameMoveKey>> watchReviewedMoveKeys();
  Future<List<GameMove>> getBlunderAndOpportunityMoves();

  // ── Opening stats ──────────────────────────────────────────────────────────

  /// Persists a list of [OpeningMoveStat]s (upsert).
  Future<void> saveStats(List<OpeningMoveStat> stats);

  /// All locally cached stats for [fen], unfiltered.
  Future<List<OpeningMoveStat>> getLocalByFen(String fen);

  /// Locally cached stats for [fen] matching exact filter values.
  Future<List<OpeningMoveStat>> getLocalByFenAndFilters({
    required String fen,
    String filterVariant,
    String? filterSpeed,
    List<String>? filterRatings,
    String? filterSince,
  });

  /// Single stat for [fen] + [moveUci] + exact filters.
  Future<OpeningMoveStat?> getLocalByFenAndMove({
    required String fen,
    required String moveUci,
    String filterVariant,
    String? filterSpeed,
    List<String>? filterRatings,
    String? filterSince,
  });

  /// Reactive stream of stats for [fen].
  Stream<List<OpeningMoveStat>> watchByFen(String fen);

  /// Stats for [fen]: local cache first, then Lichess API on miss.
  Future<List<OpeningMoveStat>> getStats({
    required String fen,
    String? speed,
    List<String>? ratings,
    String? since,
  });

  // ── Opening improvements ───────────────────────────────────────────────────

  Future<List<OpeningImprovementMove>> getImprovementMoves({
    required String speed,
    required bool sortByOccurrences,
    required int page,
    String ecoSuperGroup = '',
    String ecoGroup = '',
    int minFrequency = 5,
    String userColor = '',
    int minOccurrences = 1,
    String gameId = '',
  });

  // ── FEN opening info ───────────────────────────────────────────────────────

  /// Persists (upsert) the computed ECO classification for a single FEN.
  ///
  /// Called by [ImportOpeningMoveStatsUseCase] once per FEN after computing
  /// the fallback ECO and group fields.
  Future<void> saveFenOpeningInfo(FenOpeningInfo info);

  /// Persists a batch of [FenOpeningInfo]s in a single transaction.
  ///
  /// Preferred over [saveFenOpeningInfo] when processing a full game import,
  /// as batching is significantly faster than N individual writes.
  Future<void> saveFenOpeningInfos(List<FenOpeningInfo> infos);

  /// Returns the ECO classification for [fen], or null if not yet computed.
  Future<FenOpeningInfo?> getFenOpeningInfo(String fen);

  // ── Opening position annotations ──────────────────────────────────────────

  Future<OpeningPositionAnnotation?> getOpeningPositionAnnotation(String fen);
  Future<void> recordOpeningResult({
    required String fen,
    required bool wasCorrect,
  });

  /// Returns a set of game IDs already stored for the given [username].
  Future<Set<String>> getGameIdsForUser(String username);

  /// Returns games where [username] participated.
  /// - [limit] optional maximum number of games.
  /// - [orderByNewest] if true, most recent first; otherwise oldest first.
  Future<List<Game>> getGamesForUser(
    String username, {
    int? limit,
    bool orderByNewest = true,
  });

  // ---------------------------------------------------------------------------
  // Blunder training queries
  // ---------------------------------------------------------------------------

  /// Returns a random batch of error moves (blunders and/or missed
  /// opportunities) matching [criteria], enriched with their parent [Game].
  ///
  /// Results are ordered randomly by the database so that different sessions
  /// show different positions, minimizing repetition without requiring any
  /// in-memory tracking.
  ///
  /// [limit] caps the result size (typically [kTrainingBatchSize]).
  ///
  /// See [GameMovesDao.getErrorMovesForTrainingRandom] for the full filter
  /// semantics.
  Future<List<GameMove>> getErrorMovesForTraining({
    required BlunderTrainerCriteria criteria,
  });

  /// Returns a random batch of non-error user moves with
  /// `moveNumber >= [minMoveNumber]` and a stored FEN, enriched with their
  /// parent [Game].
  ///
  /// These positions are mixed with error positions in a training session so
  /// the user cannot assume every shown position is a mistake.
  ///
  /// [limit] caps the result size (typically [kTrainingBatchSize]).
  Future<List<GameMove>> getNonErrorMovesForTraining({
    required int limit,
    int minMoveNumber,
  });
  Future<void> incrementAnnotationStats(GameMove gm, {required bool isCorrect});

  Future<void> saveFullGameData({
    required Game game,
    required GameAnnotation annotation,
    required List<GameMove> moves,
    required List<String> fensBefore,
    Future<void> Function()? postSave,
  });

  Future<void> deleteFullGameData(String gameId);

  Future<List<String>> getFensBeforeForGame(String gameId);

  Future<List<String>> getFensWithoutStatsForGame(String gameId);

  Future<List<String>> getAllGameIdsWithNoOpeningStats();

  /// Replaces the classification tags of [gameId] with those carried by the
  /// annotations of [moves].
  Future<void> saveGameTags(String gameId, List<GameMove> moves);
}
