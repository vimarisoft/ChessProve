// data/repositories/game_stats_repository_provider.dart
//
// Riverpod provider that wires [GameStatsRepositoryImpl] with its [GameStatsDao].
//
// ## Dependency graph
//
//   appDatabaseProvider          (keepAlive singleton — defined elsewhere)
//       └── gameStatsDaoProvider (keepAlive — DAO is stateless)
//               └── gameStatsRepositoryProvider (keepAlive — impl is stateless)
//                       └── getGameStatsUseCaseProvider
//                               └── gameStatsProvider  (per screen visit)
//
// All providers up to and including [gameStatsRepositoryProvider] are keepAlive
// because they are stateless and cheap to hold.  [gameStatsProvider] is NOT
// keepAlive so that stats are always fresh after a new import.

import 'package:chess_prove/data/datasources/local/database/database_provider.dart';

import 'package:chess_prove/data/repositories/game_stats_repository_impl.dart';
import 'package:chess_prove/domain/repositories/game_stats_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'game_stats_repository_provider.g.dart';

/// Provides [GameStatsRepository] backed by [GameStatsRepositoryImpl].
///
/// The domain layer depends on the abstract [GameStatsRepository] interface,
/// never on [GameStatsRepositoryImpl] directly.
@riverpod
GameStatsRepository gameStatsRepository(Ref ref) {
  return GameStatsRepositoryImpl(ref.read(gameStatsDaoProvider));
}
