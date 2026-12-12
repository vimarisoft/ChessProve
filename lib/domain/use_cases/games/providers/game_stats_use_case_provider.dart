// presentation/games/stats/game_stats_provider.dart
//
// Riverpod providers that wire the stats pipeline:
//
//   gameStatsRepositoryProvider   (defined in data layer — keepAlive)
//       └── getGameStatsUseCaseProvider  (keepAlive)
//               └── gameStatsProvider   (NOT keepAlive — fresh on every visit)
//
// ## Why the use-case provider is here and not in the data layer
//
// The use case belongs to the domain layer; its provider is co-located with
// the screen that consumes it to avoid coupling the domain layer to Riverpod.
// The repository provider lives in the data layer because it owns the DAO.
//
// ## Lifecycle of gameStatsProvider
//
// NOT keepAlive — disposed when the stats screen is left.  On re-entry the
// stats are re-fetched, which is desirable: the user may have imported new
// games while away and expects fresh numbers.

import 'package:chess_prove/data/repositories/game_stats_repository_provider.dart';
import 'package:chess_prove/domain/entities/game_stats.dart';
import 'package:chess_prove/domain/use_cases/games/get_game_stats_use_case.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'game_stats_use_case_provider.g.dart';

// ── Use-case provider ─────────────────────────────────────────────────────────

/// Provides [GetGameStatsUseCase] with [GameStatsRepository] injected.
///
@riverpod
GetGameStatsUseCase getGameStatsUseCase(Ref ref) {
  // Depends on the repository interface, never on the DAO or impl directly.
  return GetGameStatsUseCase(ref.watch(gameStatsRepositoryProvider));
}

// ── Stats provider ────────────────────────────────────────────────────────────

/// Fetches [GameStats] for the current stats-screen visit.
///
/// Consumed by [GameStatsScreen] via [ref.watch(gameStatsProvider)].
/// The [AsyncValue] maps to:
///   [AsyncLoading] → centered [CircularProgressIndicator]
///   [AsyncData]    → stats panel widgets
///   [AsyncError]   → error message
@riverpod
Future<GameStats> gameStats(Ref ref) {
  return ref.watch(getGameStatsUseCaseProvider).call();
}
