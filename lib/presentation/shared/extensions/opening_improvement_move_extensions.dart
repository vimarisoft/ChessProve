import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/opening_improvement_move.dart';

extension MovePresentation on OpeningImprovementMove {
  String get fullMoveNotation {
    return '${chess_utils.getMoveNotation(fenBefore)}$playedSan';
  }
}
