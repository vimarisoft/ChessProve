import '../entities/move_tag.dart';
import 'move_context.dart';

/// Prefix of the comment Lichess attaches (from its server analysis) to a
/// move that throws away a forced mate.
const _lostMateComment = 'Lost forced checkmate sequence';

/// Whether a move that took the evaluation (White's perspective) from
/// [evalBeforeMove] to [evalAfterMove] is a severe mistake for the side
/// given by [byWhite]. A missing evaluation (the first plies of a game have
/// none) means there was no mistake to speak of.
bool _isSevereMistake(
  int? evalBeforeMove,
  int? evalAfterMove, {
  required bool byWhite,
  required int thresholdCp,
}) {
  if (evalBeforeMove == null || evalAfterMove == null) return false;
  final evalDelta = evalAfterMove - evalBeforeMove;
  return byWhite ? evalDelta <= -thresholdCp : evalDelta >= thresholdCp;
}

/// Classifies who is responsible for the blunder in [move]:
/// - [MoveTag.originOpponentErrorMissed]: Lichess flagged the move as losing
///   a forced checkmate, or the opponent's last move was a severe mistake
///   and the user's previous move was not.
/// - [MoveTag.originUnclassified]: an evaluation needed for the decision is
///   missing (the evaluation before the move).
/// - [MoveTag.originOwn]: any other case.
/// The current move's outcome is deliberately **not** considered:
/// a missed opportunity remains a missed opportunity
/// even if the user also blundered on the response and worsened
/// the position further.
MoveTag classifyOrigin(MoveContext ctx) {
  final move = ctx.move;
  if (move.judgmentComment?.startsWith(_lostMateComment) ?? false) {
    return MoveTag.originOpponentErrorMissed;
  }

  final before = move.evalBefore;
  if (before == null) return MoveTag.originUnclassified;

  final userIsWhite = move.isWhiteMove;
  final threshold = ctx.config.severeMistakeCp;
  final opponentErred = _isSevereMistake(
    move.evalBefore2,
    before,
    byWhite: !userIsWhite,
    thresholdCp: threshold,
  );
  final userErredBefore = _isSevereMistake(
    move.evalBefore3,
    move.evalBefore2,
    byWhite: userIsWhite,
    thresholdCp: threshold,
  );
  return opponentErred && !userErredBefore
      ? MoveTag.originOpponentErrorMissed
      : MoveTag.originOwn;
}
