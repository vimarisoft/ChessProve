// lib/presentation/habit_trainer/move_evaluation_result.dart
import 'package:chess_prove/presentation/habit_trainer/habit_trainer_constants.dart';
import 'package:chess_prove/presentation/shared/widgets/trainer_message_panel.dart'
    show MoveQuality;

/// How much a move cost, from the player's perspective (positive = better for
/// the player).
///
/// Used for Habit-1 guesses (the opponent's best move against the guess) and
/// for Habit-2 moves (the position before against the position after).
class MoveEvaluationResult {
  const MoveEvaluationResult({
    required this.evalBefore,
    required this.evalAfter,
  });

  /// Centipawn evaluation of the reference position; null if unavailable.
  final int? evalBefore;

  /// Centipawn evaluation after the move; null if unavailable.
  final int? evalAfter;

  /// Centipawn loss, never negative. Null if either evaluation is missing.
  int? get cpLoss {
    final before = evalBefore;
    final after = evalAfter;
    if (before == null || after == null) return null;
    final delta = after - before;
    return delta < 0 ? -delta : 0;
  }

  /// Quality derived from [cpLoss]; an unknown loss counts as good so the
  /// player is never penalized for a missing evaluation.
  MoveQuality get quality {
    final loss = cpLoss;
    if (loss == null) return MoveQuality.good;
    if (loss <= kExcellentThresholdCp) return MoveQuality.excellent;
    if (loss <= kGoodThresholdCp) return MoveQuality.good;
    if (loss <= kInaccuracyThresholdCp) return MoveQuality.inaccuracy;
    if (loss <= kMistakeThresholdCp) return MoveQuality.mistake;
    return MoveQuality.blunder;
  }

  /// True when [cpLoss] exceeds [kBlunderWarningThresholdCp].
  bool get isBlunder {
    final loss = cpLoss;
    return loss != null && loss > kBlunderWarningThresholdCp;
  }
}
