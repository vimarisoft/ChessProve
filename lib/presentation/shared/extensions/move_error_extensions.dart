import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';

/// Quick questions about the classification of an analyzed move.
extension MoveErrorOrigin on GameMove {
  /// Origin tag of the move, or null when it is not an analyzed error.
  MoveTag? get originTag =>
      gameMoveAnnotation?.tags.tagOf(MoveTagCategory.origin);

  /// The opponent's last move was a severe mistake the user did not exploit.
  bool get isMissedOpportunity =>
      originTag == MoveTag.originOpponentErrorMissed;

  /// Analyzed error that is not a missed opportunity: the user's own
  /// blunder, or one whose origin is unknown.
  bool get isOwnError => originTag != null && !isMissedOpportunity;
}
