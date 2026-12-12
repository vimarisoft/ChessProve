import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'reviewed_moves_provider.g.dart';

/// Keys of every move flagged as reviewed, straight from the database.
///
/// Single source of truth for the reviewed flag in the UI: list rows, app bars
/// and filters read it instead of the annotation carried by a loaded
/// [GameMove]. Kept alive so any screen finds data on its first frame.
@Riverpod(keepAlive: true)
Stream<Set<GameMoveKey>> reviewedMoveKeys(Ref ref) {
  return ref.watch(databaseRepositoryProvider).watchReviewedMoveKeys();
}

/// Whether the move identified by [key] is reviewed.
///
/// Selecting a bool makes a widget rebuild only when its own flag flips, not
/// on every emission of the set.
@riverpod
bool isMoveReviewed(Ref ref, GameMoveKey key) {
  return ref.watch(
    reviewedMoveKeysProvider.select(
      (keys) => keys.value?.contains(key) ?? false,
    ),
  );
}
