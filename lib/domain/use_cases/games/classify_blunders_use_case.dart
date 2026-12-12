import '../../classifiers/blunder_classifier.dart';
import '../../entities/clock.dart';
import '../../entities/game_move.dart';
import '../../repositories/database_repository.dart';

class ClassifyBlundersUseCase {
  final DatabaseRepository repository;

  ClassifyBlundersUseCase(this.repository);

  /// Classifies the user's blunders of the stored game [gameId] and stores
  /// the result, replacing any previous classification of that game.
  Future<void> call(String gameId) async {
    final metadata = await repository.getMetadata(gameId);
    if (metadata == null) return;

    final moves = await repository.getGameMoves(gameId);
    if (moves.isEmpty) return;

    await classifyAndSave(
      gameId,
      moves,
      isUserWhite: metadata.userIsWhite,
      clock: moves.first.game?.clock,
    );
  }

  /// Classifies the user's blunders in [moves], which are already in memory,
  /// and stores the tags, replacing any previous classification of [gameId].
  /// The moves must already be saved.
  Future<void> classifyAndSave(
    String gameId,
    List<GameMove> moves, {
    required bool isUserWhite,
    Clock? clock,
  }) => repository.saveGameTags(
    gameId,
    classifyGameBlunders(moves, isUserWhite: isUserWhite, clock: clock),
  );
}
