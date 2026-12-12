// test/presentation/habit_trainer/move_evaluation_result_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/presentation/habit_trainer/habit_trainer_constants.dart';
import 'package:chess_prove/presentation/habit_trainer/move_evaluation_result.dart';
import 'package:chess_prove/presentation/shared/widgets/trainer_message_panel.dart'
    show MoveQuality;

void main() {
  MoveEvaluationResult loss(int cp) =>
      MoveEvaluationResult(evalBefore: 0, evalAfter: -cp);

  test('a gain is not a loss', () {
    expect(const MoveEvaluationResult(evalBefore: 10, evalAfter: 80).cpLoss, 0);
  });

  test('quality follows the thresholds', () {
    expect(loss(kExcellentThresholdCp).quality, MoveQuality.excellent);
    expect(loss(kGoodThresholdCp).quality, MoveQuality.good);
    expect(loss(kInaccuracyThresholdCp).quality, MoveQuality.inaccuracy);
    expect(loss(kMistakeThresholdCp).quality, MoveQuality.mistake);
    expect(loss(kMistakeThresholdCp + 1).quality, MoveQuality.blunder);
  });

  test('a blunder is a loss above the warning threshold', () {
    expect(loss(kBlunderWarningThresholdCp).isBlunder, isFalse);
    expect(loss(kBlunderWarningThresholdCp + 1).isBlunder, isTrue);
  });

  test('a missing evaluation counts as good and never as a blunder', () {
    const unknown = MoveEvaluationResult(evalBefore: null, evalAfter: 5);

    expect(unknown.cpLoss, isNull);
    expect(unknown.quality, MoveQuality.good);
    expect(unknown.isBlunder, isFalse);
  });
}
