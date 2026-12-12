// domain/use_cases/errors/compare_tag_stats.dart

import 'package:chess_prove/core/config/suggestion_config.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/error_scope.dart';
import 'package:chess_prove/domain/entities/error_stats.dart';
import 'package:chess_prove/domain/entities/error_window.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/domain/entities/tag_comparison.dart';
import 'package:chess_prove/domain/entities/tag_trend.dart';
import 'package:chess_prove/domain/repositories/error_stats_repository.dart';

/// Compares the tag distribution of the latest errors with the errors just
/// before them. Shared by the home suggestions and the stats screen.
///
/// It applies no thresholds: callers decide what is significant.
class CompareTagStats {
  CompareTagStats({required this.errorStats, required this.config});

  final ErrorStatsRepository errorStats;
  final SuggestionConfig config;

  /// Compares the two windows of [scope], keeping only real tags
  /// (emitted, not placeholders) of the given [categories].
  Future<TagComparison> call({
    required ErrorScope scope,
    required Set<MoveTagCategory> categories,
  }) async {
    final size = config.windowSize;
    final (current, previous) = await (
      _stats(scope, (limit: size, skip: 0)),
      _stats(scope, (limit: size, skip: size)),
    ).wait;

    final tags = {...current.counts.keys, ...previous.counts.keys}.where(
      (tag) =>
          categories.contains(tag.category) &&
          tag.isEmitted &&
          !tag.isPlaceholder,
    );

    final trends = [
      for (final tag in tags)
        TagTrend(
          tag: tag,
          currentCount: current.counts[tag] ?? 0,
          currentTotal: current.totalErrors,
          previousCount: previous.counts[tag] ?? 0,
          previousTotal: previous.totalErrors,
        ),
    ]..sort(_mostFrequentFirst);

    return TagComparison(
      currentTotal: current.totalErrors,
      previousTotal: previous.totalErrors,
      trends: trends,
    );
  }

  Future<TagStats> _stats(ErrorScope scope, ErrorWindow window) => errorStats
      .tagStats(BlunderCommonCriteria(tags: scope.tags, window: window));

  static int _mostFrequentFirst(TagTrend a, TagTrend b) {
    final byCurrent = b.currentCount.compareTo(a.currentCount);
    return byCurrent != 0
        ? byCurrent
        : b.previousCount.compareTo(a.previousCount);
  }
}
