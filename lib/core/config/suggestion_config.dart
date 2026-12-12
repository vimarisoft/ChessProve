import 'package:freezed_annotation/freezed_annotation.dart';

part 'suggestion_config.freezed.dart';

/// Thresholds used to build training suggestions and the error-stats
/// comparison. Shares are fractions in [0, 1].
@freezed
abstract class SuggestionConfig with _$SuggestionConfig {
  const factory SuggestionConfig({
    /// Errors per window: the current one is the latest [windowSize] errors,
    /// the previous one the [windowSize] before them.
    @Default(100) int windowSize,

    /// Minimum errors in the current / previous window to compare them.
    @Default(30) int minCurrentSample,
    @Default(50) int minPreviousSample,

    /// Minimum errors carrying a tag in the current window.
    @Default(5) int minTagOccurrences,

    /// Minimum share for the most frequent tag of a category to be
    /// suggested as frequent.
    @Default(0.001) double frequentShare,

    /// Minimum share change (current - previous) to report a tag as
    /// worsening .
    @Default(0.07) double minShareChange,

    /// Minimum share drop to report a tag as improving. Lower than
    /// [minShareChange]: a compliment tolerates less evidence than a warning.
    @Default(0.001) double minShareDrop,
  }) = _SuggestionConfig;
}
