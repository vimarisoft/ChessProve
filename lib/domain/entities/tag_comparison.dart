// domain/entities/tag_comparison.dart

import 'tag_trend.dart';

/// Current vs previous error window for a set of tags, with the size of both
/// windows so callers can decide whether the sample is large enough.
class TagComparison {
  const TagComparison({
    required this.currentTotal,
    required this.previousTotal,
    required this.trends,
  });

  /// Errors in the current / previous window.
  final int currentTotal;
  final int previousTotal;

  /// One row per tag seen in either window, most frequent now first.
  final List<TagTrend> trends;
}
