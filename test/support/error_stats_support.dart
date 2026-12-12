// test/support/error_stats_support.dart

import 'package:chess_prove/core/config/suggestion_config.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/error_scope.dart';
import 'package:chess_prove/domain/entities/error_stats.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/domain/entities/tag_comparison.dart';
import 'package:chess_prove/domain/entities/tag_trend.dart';
import 'package:chess_prove/domain/repositories/error_stats_repository.dart';

/// Thresholds fixed for tests, independent of the app defaults. Tests use
/// values clearly on one side of them to stay clear of floating-point limits.
const testConfig = SuggestionConfig(
  windowSize: 100,
  minCurrentSample: 30,
  minPreviousSample: 50,
  minTagOccurrences: 5,
  frequentShare: 0.05,
  minShareChange: 0.07,
);

/// Statistics of one window: [total] errors and the count of each tag.
TagStats stats(int total, [Map<MoveTag, int> counts = const {}]) =>
    TagStats(totalErrors: total, counts: counts);

TagTrend trend(
  MoveTag tag,
  int now,
  int before, {
  int currentTotal = 100,
  int previousTotal = 100,
}) => TagTrend(
  tag: tag,
  currentCount: now,
  currentTotal: currentTotal,
  previousCount: before,
  previousTotal: previousTotal,
);

TagComparison comparison(
  List<TagTrend> trends, {
  int current = 100,
  int previous = 100,
}) => TagComparison(
  currentTotal: current,
  previousTotal: previous,
  trends: trends,
);

/// Repository whose answers are programmed per scope and window. Anything
/// not programmed is an empty window.
class FakeErrorStatsRepository implements ErrorStatsRepository {
  final _stats = <(ErrorScope, bool), TagStats>{};

  /// Every criteria received by [tagStats], in order.
  final calls = <BlunderCommonCriteria>[];

  void program(
    ErrorScope scope, {
    required TagStats current,
    required TagStats previous,
  }) {
    _stats[(scope, true)] = current;
    _stats[(scope, false)] = previous;
  }

  @override
  Future<TagStats> tagStats(BlunderCommonCriteria criteria) async {
    calls.add(criteria);
    final scope = criteria.tags.contains(MoveTag.originOpponentErrorMissed)
        ? ErrorScope.missedOpportunities
        : ErrorScope.all;
    final isCurrent = criteria.window!.skip == 0;
    return _stats[(scope, isCurrent)] ?? stats(0);
  }

  @override
  Future<ErrorStats> errorStats(BlunderCommonCriteria criteria) =>
      throw UnimplementedError();
}
