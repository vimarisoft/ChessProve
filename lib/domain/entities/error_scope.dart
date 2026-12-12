import 'package:chess_prove/domain/entities/move_tag.dart';

/// Universe of errors a statistic or suggestion refers to.
enum ErrorScope {
  /// Every error.
  all,

  /// Only errors where the opponent had blundered first and it was missed.
  missedOpportunities;

  /// Tags that select this scope; also the trainer filter for it.
  Set<MoveTag> get tags => switch (this) {
    all => const {},
    missedOpportunities => const {MoveTag.originOpponentErrorMissed},
  };
}
