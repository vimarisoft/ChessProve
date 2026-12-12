/// Providers and notifiers for the Games screen.
///
/// This file contains all Riverpod state management logic needed by the Games
/// screen: game synchronization from Lichess, the local games stream, and
/// per-game mutation operations (mark as reviewed, toggle favorite, fetch
/// moves).
///
/// ## Import guard
///
/// [SyncGames] uses [AsyncValue] as its state type, which means:
/// - [AsyncLoading] → an import is currently in progress.
/// - [AsyncData]    → idle (no import running, or last import completed).
/// - [AsyncError]   → last import failed.
///
/// The UI should disable the import button whenever
/// `ref.watch(syncGamesProvider).isLoading` is `true`. The notifier also
/// enforces this guard internally in [SyncGames.sync], so even if the button
/// is somehow pressed again (e.g. programmatic call), the duplicate import is
/// silently ignored.
library;

import 'package:chess_prove/core/config/feature_flags.dart';
import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/data/repositories/game_stats_repository_provider.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/opening_improvement_move.dart';
import 'package:chess_prove/domain/use_cases/games/import_opening_move_stats_params.dart';
import 'package:chess_prove/domain/use_cases/games/providers/import_games_from_lichess_use_case_provider.dart';
import 'package:chess_prove/domain/use_cases/games/import_games_params.dart';
import 'package:chess_prove/domain/use_cases/games/providers/import_opening_move_stats_for_missing_fens_use_case_provider.dart';
import 'package:chess_prove/presentation/home/home_provider.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_constants.dart';
import 'package:chess_prove/presentation/providers/import_progress_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'games_screen_providers.g.dart';

// ---------------------------------------------------------------------------
// SyncGames — import orchestration notifier
// ---------------------------------------------------------------------------

/// Manages the lifecycle of a Lichess game import operation.
///
/// State meanings:
/// - [AsyncData]    — idle; no import is running.
/// - [AsyncLoading] — an import is in progress; the UI must disable the
///                    trigger button to prevent concurrent imports.
/// - [AsyncError]   — the last import failed.
///
/// ### keepAlive: true
///
/// Required so Riverpod does not dispose the notifier when the user navigates
/// away from the Games screen. Without it, leaving the screen drops all
/// listeners, the notifier is destroyed, and on re-entry a fresh instance
/// starts with [AsyncData] — making the button reappear mid-import.
///

@Riverpod(keepAlive: true)
class SyncGames extends _$SyncGames {
  @override
  FutureOr<void> build() {}

  /// Starts a Lichess import with the given [params].
  ///
  /// Does nothing if an import is already in progress ([state.isLoading]).
  ///
  /// ### Why no AsyncValue.guard?
  ///
  /// [AsyncValue.guard] re-throws the caught exception after writing
  /// [AsyncError] to state. In Riverpod 3, a thrown exception from a notifier
  /// method triggers the automatic retry mechanism, which disposes the current
  /// [Ref] and rebuilds — causing [UnmountedRefException] on any subsequent
  /// use of [ref]. We therefore catch errors manually, write [AsyncError]
  /// ourselves, and never rethrow.
  Future<void> sync(ImportGamesParams params) async {
    // Guard: ignore the call if an import is already running.
    if (state.isLoading) return;

    final progressNotifier = ref.read(importProgressProvider.notifier);
    progressNotifier.reset();
    progressNotifier.startIndexing();

    state = const AsyncLoading();

    try {
      await ref
          .read(importGamesFromLichessUseCaseProvider)
          .call(
            params,
            onProgress: (imported, total) {
              if (!ref.mounted) return;
              if (imported == 0) {
                progressNotifier.startImport(total);
              } else {
                progressNotifier.updateImported(imported);
              }
            },
            onComplete: (games) {
              if (!ref.mounted) return;
              if (games.isEmpty) {
                progressNotifier.complete();
                return;
              }
              games.sort((a, b) => a.createdAt.compareTo(b.createdAt));
              final globalFirst = DateTime.fromMillisecondsSinceEpoch(
                games.first.createdAt,
              );
              final globalLast = DateTime.fromMillisecondsSinceEpoch(
                games.last.createdAt,
              );
              progressNotifier.complete(first: globalFirst, last: globalLast);
            },
            onError: (error) {
              if (!ref.mounted) return;
              progressNotifier.fail(error);
            },
          );

      if (!ref.mounted) return;
      if (kOpeningsEnabled) {
        await ref
            .read(importOpeningMoveStatsForMissingFensUseCaseProvider)
            .call(
              ImportOpeningMoveStatsParams(),
              onProgress: (imported, total) {
                if (!ref.mounted) return;
                if (imported == 1) {
                  progressNotifier.startStatsImport(total);
                } else {
                  progressNotifier.updateStatsImported(imported);
                }
              },
              onComplete: (gameIds) {
                if (!ref.mounted) return;

                progressNotifier.completeStats();
              },
              onError: (error) {
                if (!ref.mounted) return;
                progressNotifier.fail(error);
              },
            );
      }
      if (!ref.mounted) return;
      // Mark as idle on success.
      state = const AsyncData(null);
    } catch (e, st) {
      // Write the error state manually — do NOT rethrow, as rethrowing from
      // a notifier method triggers Riverpod 3's automatic retry which would
      // dispose this Ref and cause UnmountedRefException.
      if (!ref.mounted) return;
      state = AsyncError(e, st);
      progressNotifier.fail(e);
    } finally {
      // Imported games change the error statistics behind the home cards.
      if (ref.mounted) ref.invalidate(homeActionsProvider);
    }
  }
}

// ---------------------------------------------------------------------------
// Local games stream
// ---------------------------------------------------------------------------

/// Provides a reactive stream of all locally stored games.
///
/// Rebuilds automatically whenever the underlying database emits a new list,
/// for example after a [SyncGames.sync] call completes.
/// Reactive stream of all locally stored games.
///
/// While an import is running it does not subscribe to the database: every
/// saved game would otherwise re-read and re-map the whole table. The list
/// refreshes once when the import ends.
@riverpod
Stream<List<Game>> localGamesStream(Ref ref) {
  if (ref.watch(syncGamesProvider).isLoading) return const Stream.empty();
  return ref.watch(databaseRepositoryProvider).watchLocalGames();
}

// ---------------------------------------------------------------------------
// Per-game mutations
// ---------------------------------------------------------------------------

/// Marks the game identified by [gameId] as reviewed in the local database.
@riverpod
Future<void> markGameAsReviewed(Ref ref, String gameId) async {
  return ref.watch(databaseRepositoryProvider).markAsReviewed(gameId);
}

/// Toggles the favorite status of the game identified by [gameId].
@riverpod
Future<void> toggleGameFavorite(Ref ref, String gameId) async {
  return ref.watch(databaseRepositoryProvider).toggleFavorite(gameId);
}

/// Fetches the full ordered move list for the game identified by [gameId].
@riverpod
Future<List<GameMove>> gameMoves(Ref ref, String gameId) async {
  return ref.watch(databaseRepositoryProvider).getGameMoves(gameId);
}

@riverpod
Stream<List<GameMove>> gameMovesStream(Ref ref, String gameId) {
  return ref.watch(databaseRepositoryProvider).watchGameMoves(gameId);
}

/// Fetches opening improvement moves for a single game.
///
/// Uses fixed filter defaults (no ECO filter, no color filter, minFrequency=5,
/// minOccurrences=1, sorted by margin) since the game detail view is not meant
/// to be filtered — it simply shows all improvements detected in that game.
@riverpod
Future<List<OpeningImprovementMove>> gameImprovements(
  Ref ref,
  String gameId,
) async {
  final db = ref.read(databaseRepositoryProvider);
  return db.getImprovementMoves(
    speed: '',
    sortByOccurrences: false,
    page: 0,
    gameId: gameId,
    minFrequency: minFreqInOpeningStats,
    minOccurrences: 1,
  );
}

/// Whether no games are stored locally.
///
/// Uses a cheap count instead of loading the games table. It is re-evaluated
/// whenever an import starts or ends, so the result stays current.
@riverpod
Future<bool> hasNoLocalGames(Ref ref) async {
  ref.watch(syncGamesProvider);
  return await ref.watch(gameStatsRepositoryProvider).totalGames() == 0;
}
