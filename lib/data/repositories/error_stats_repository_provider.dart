//
// Riverpod provider that wires [GameErrorStatsRepositoryImpl] with its [GameErrorStatsDao].
//

import 'package:chess_prove/data/datasources/local/database/database_provider.dart';
import 'package:chess_prove/data/repositories/error_stats_repository_impl.dart';

import 'package:chess_prove/data/repositories/game_stats_repository_impl.dart';
import 'package:chess_prove/domain/repositories/error_stats_repository.dart';
import 'package:chess_prove/domain/repositories/game_stats_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'error_stats_repository_provider.g.dart';

/// Provides [GameStatsRepository] backed by [GameStatsRepositoryImpl].
///
/// The domain layer depends on the abstract [GameStatsRepository] interface,
/// never on [GameStatsRepositoryImpl] directly.
@riverpod
ErrorStatsRepository errorStatsRepository(Ref ref) {
  return ErrorStatsRepositoryImpl(ref.read(errorStatsDaoProvider));
}
