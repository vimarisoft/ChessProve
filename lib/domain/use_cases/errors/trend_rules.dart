// domain/use_cases/errors/trend_rules.dart

import 'package:chess_prove/core/config/suggestion_config.dart';
import 'package:chess_prove/domain/entities/tag_comparison.dart';
import 'package:chess_prove/domain/entities/tag_trend.dart';

/// How a tag evolved between the previous and the current window.
enum TrendVerdict {
  worsening,
  improving,
  stable,

  /// A window is too small to compare, so no conclusion is drawn.
  unknown,
}

/// The single place that decides when a change in share is significant.
/// Used by the home suggestions and the trends table.
extension TrendRules on SuggestionConfig {
  TrendVerdict verdict(TagComparison comparison, TagTrend trend) {
    if (comparison.currentTotal < minCurrentSample ||
        comparison.previousTotal < minPreviousSample) {
      return TrendVerdict.unknown;
    }
    if (trend.change >= minShareChange &&
        trend.currentCount >= minTagOccurrences) {
      return TrendVerdict.worsening;
    }
    if (trend.change <= -minShareChange &&
        trend.previousCount >= minTagOccurrences) {
      return TrendVerdict.improving;
    }
    return TrendVerdict.stable;
  }

  /// What each trend of [comparison] shows in the trends table, in the same
  /// order. Only the biggest worsening and the biggest improvement are
  /// marked, and only when the change goes in that direction. With windows
  /// too small to compare, every row is unknown.
  List<TrendVerdict> highlights(TagComparison comparison) {
    final trends = comparison.trends;
    if (trends.isEmpty) return const [];
    if (verdict(comparison, trends.first) == TrendVerdict.unknown) {
      return List.filled(trends.length, TrendVerdict.unknown);
    }
    final worst = trends.reduce((a, b) => b.change > a.change ? b : a);
    final best = trends.reduce((a, b) => b.change < a.change ? b : a);
    return [
      for (final t in trends)
        if (t == worst && t.change > 0)
          TrendVerdict.worsening
        else if (t == best && t.change < 0)
          TrendVerdict.improving
        else
          TrendVerdict.stable,
    ];
  }
}
