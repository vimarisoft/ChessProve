// domain/entities/home_target.dart

import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/use_cases/games/import_games_params.dart';

/// Where an action button leads, with the exact configuration of that screen.
sealed class HomeTarget {
  const HomeTarget();
}

/// Games screen with the import dialog open on [mode].
class ImportGamesTarget extends HomeTarget {
  final ImportMode mode;

  const ImportGamesTarget(this.mode);
}

/// Blunder trainer with its criteria sheet open, pre-filled with [criteria].
class TrainBlundersTarget extends HomeTarget {
  final BlunderTrainerCriteria criteria;

  const TrainBlundersTarget(this.criteria);
}
