import 'package:freezed_annotation/freezed_annotation.dart';

part 'classification_config.freezed.dart';

/// Thresholds used by the blunder classifiers.
@freezed
abstract class ClassificationConfig with _$ClassificationConfig {
  const factory ClassificationConfig({
    /// Minimum material loss (centipawns) that counts as significant.
    @Default(200) int lossThresholdCp,

    /// Evaluation swing (centipawns) from which a move is a severe mistake.
    @Default(200) int severeMistakeCp,

    /// Evaluation (centipawns, user's point of view) from which the user is
    /// better or worse.
    @Default(100) int advantageBetterCp,

    /// Evaluation (centipawns, user's point of view) from which the user is
    /// clearly winning or losing.
    @Default(300) int advantageClearCp,

    /// Remaining time below this fraction of the estimated total time is
    /// critical, with [clockCriticalMinCentis] as a floor.
    @Default(0.08) double clockCriticalFraction,
    @Default(500) int clockCriticalMinCentis,

    /// Remaining time below this fraction of the estimated total time is low.
    @Default(0.25) double clockLowFraction,

    /// Time spent below this fraction of the per-move budget is instant.
    @Default(0.1) double thinkInstantFraction,

    /// Time spent above this multiple of the per-move budget is long.
    @Default(2.0) double thinkLongFraction,
  }) = _ClassificationConfig;
}

// Opening improvement constants should be in his own class
