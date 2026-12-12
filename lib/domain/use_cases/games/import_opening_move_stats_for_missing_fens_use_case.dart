library;

import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/repositories/database_repository.dart';
import 'package:chess_prove/domain/use_cases/games/import_opening_move_stats_params.dart';
import 'package:chess_prove/domain/use_cases/games/import_opening_move_stats_use_case.dart';
import 'package:material_ui/material_ui.dart';

class ImportOpeningMoveStatsForMissingFensUseCase {
  /// Repository that provides read/write access to the local SQLite database.
  final DatabaseRepository databaseRepo;
  final ImportOpeningMoveStatsUseCase importOpeningMoveStatsUseCase;

  // -------------------------------------------------------------------------
  // Constructor
  // -------------------------------------------------------------------------

  /// Creates an [ImportOpeningMoveStatsForMissingFensUseCase].
  ///
  /// All parameters are required.  Riverpod providers supply them via
  /// constructor injection, keeping this class free of any Riverpod
  /// annotation — it is a plain Dart class testable without Flutter.
  ImportOpeningMoveStatsForMissingFensUseCase({
    required this.databaseRepo,

    required this.importOpeningMoveStatsUseCase,
  });

  // -------------------------------------------------------------------------
  // Public API
  // -------------------------------------------------------------------------

  /// Executes the import according to [params].
  ///
  /// ### Parameters
  /// - [params] — speed, dates and ratings optional criteria
  /// - [onProgress] — optional callback invoked after each game statistics are persisted.
  ///   Receives `(savedSoFar, totalToSave)`.  Useful for driving a progress
  ///   indicator in the UI.
  /// - [onComplete] — optional callback invoked once when all games have been
  ///   saved.  Receives the list of [Game] entities that were persisted in
  ///   this batch.
  /// - [onError] — optional callback invoked if an unrecoverable error occurs.
  ///   The exception is also re-thrown so callers that prefer try/catch can
  ///   handle it there.
  ///
  /// ### Returns
  /// The number of games whose stats where updated.  Returns `0` if
  /// there was nothing to import (already up to date or empty response).
  ///
  /// ### Throws
  /// - `RateLimitException` when Lichess returns HTTP 429.
  /// - `ApiException` on any other non-2xx HTTP response.
  /// - `ArgumentError` when [params] fails validation (e.g. dateRange mode
  ///   with missing dates).
  Future<int> call(
    ImportOpeningMoveStatsParams params, {
    void Function(int imported, int total)? onProgress,
    void Function(List<String> importedGames)? onComplete,
    void Function(String error)? onError,
  }) async {
    try {
      // ------------------------------------------------------------------
      // Step 1 — Load all game Ids from the local database.
      final gameIds = await databaseRepo.getAllGameIdsWithNoOpeningStats();

      // ------------------------------------------------------------------
      // Step 2 — Obtain FENs without stored opening stats and fetch them
      //
      if (gameIds.isEmpty) {
        onComplete?.call([]);
        return 0;
      }
      int saved = 0;
      for (final gameId in gameIds) {
        saved++;
        onProgress?.call(saved, gameIds.length);
        final missingFens = await databaseRepo.getFensWithoutStatsForGame(
          gameId,
        );

        await importOpeningMoveStatsUseCase.call(
          fens: missingFens,
          params: params,
        );
        await databaseRepo.markAsOpeningStatsRetrieved(gameId);
      }

      onComplete?.call(gameIds);
      return saved;
    } catch (e, stack) {
      // Log for diagnostics; the exception is also forwarded to the caller.
      // In production, replace print() with your structured logger.
      debugPrint(
        '[ImportOpeningMoveStatsForMissingFensUseCase] Error: $e\n$stack',
      );
      onError?.call(e.toString());
      rethrow;
    }
  }
}
