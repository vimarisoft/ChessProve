// lib/presentation/shared/engine/engine_repository_provider.dart
import 'package:chess_prove/data/repositories/lco_engine_repository_impl.dart';
import 'package:chess_prove/data/repositories/stockfish_engine_repository_impl.dart';
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/repositories/engine_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'engine_repository_provider.g.dart';

/// The single, long-lived repository of each engine.
///
/// `keepAlive` keeps the native process across screens; invalidating the
/// provider (for instance when the app closes) disposes the engine.
@Riverpod(keepAlive: true)
EngineRepository engineRepository(Ref ref, EngineType type) {
  final EngineRepository repository = switch (type) {
    EngineType.stockfish => StockfishEngineRepositoryImpl(),
    EngineType.maia => Lc0EngineRepositoryImpl(),
  };
  ref.onDispose(repository.dispose);
  return repository;
}

/// Every level an opponent can play at, grouped by engine in the order of
/// [EngineType] and weakest first inside each group.
@riverpod
List<EngineLevel> opponentLevels(Ref ref) => [
  for (final type in EngineType.values)
    ...ref.watch(engineRepositoryProvider(type)).levels,
];
