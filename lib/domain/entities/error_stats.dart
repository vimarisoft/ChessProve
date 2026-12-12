// domain/entities/error_stats.dart

import 'move_tag.dart';

/// Aggregated error statistics produced by `GameErrorStatsDao` and rendered
/// by the dedicated error-stats screen.
///
/// ## Semantics
///
/// - [totalErrors] / [reviewedErrors] are counts of analyzed error moves.
///   "Error" here means a move carrying at least one classification tag
///   (currently every `judgmentName == Blunder`).
/// - [totalGames]
/// - [categoryStats] maps each [MoveTagCategory] to the per-tag counts that
///   actually appear under the current filter. Tags with zero occurrences are
///   omitted; the presentation layer fills them from [MoveTag.of] when it
///   needs a complete legend.
/// - For multi-valued categories (`tacticalTheme`, `endgameType`) the same
///   move may contribute to more than one tag, so the counts do not partition
///   [totalErrors] and their percentages may sum to more than 100%.
/// - If these stats come from a query with a "last n blunders" criteria,
///   totalGames and the weekly games are not coherent with the errors.
class ErrorStats {
  const ErrorStats({
    required this.totalErrors,
    required this.reviewedErrors,
    required this.totalGames,
    required this.categoryStats,
    required this.weeklyTrend,
  });

  final int totalErrors;
  final int reviewedErrors;

  /// Games under the game-level filters (date, opening). Denominator of
  /// [errorsPerGame].
  final int totalGames;

  /// Average errors per game; 0 when there are no games.
  double get errorsPerGame => totalGames == 0 ? 0 : totalErrors / totalGames;

  /// Per-category tag counts, keyed by [MoveTagCategory]. Every category that
  /// the caller asked for is present (possibly with an empty list).
  final Map<MoveTagCategory, List<TagCount>> categoryStats;

  /// Errors and games per ISO week start, oldest first. Empty when no data.
  final List<WeeklyErrorCount> weeklyTrend;

  /// Reviewed ratio in [0, 1]. 0 when [totalErrors] is 0.
  double get reviewedRate =>
      totalErrors == 0 ? 0 : reviewedErrors / totalErrors;

  factory ErrorStats.empty() => const ErrorStats(
    totalErrors: 0,
    reviewedErrors: 0,
    totalGames: 0,
    categoryStats: {},
    weeklyTrend: [],
  );
}

/// Number of moves that carry [tag] under the current filter.
class TagCount {
  const TagCount({required this.tag, required this.moves});
  final MoveTag tag;
  final int moves;
}

/// Errors and games recorded in the week starting at [weekStart] (UTC).
/// [games] is the number of games in that week under the game-level filters
/// (date, opening), so [errorsPerGame] is independent of how much was played.
class WeeklyErrorCount {
  const WeeklyErrorCount({
    required this.weekStart,
    required this.errors,
    required this.games,
  });
  final DateTime weekStart;
  final int errors;
  final int games;

  /// Average errors per game; 0 when no games were played.
  double get errorsPerGame => games == 0 ? 0 : errors / games;
}

/// Error count and per-tag counts of a set of errors. It carries no
/// game-level data, so it stays coherent when the criteria have a window.
class TagStats {
  const TagStats({required this.totalErrors, required this.counts});

  final int totalErrors;

  /// Errors carrying each tag. Tags with no errors are absent.
  final Map<MoveTag, int> counts;

  /// Fraction of errors carrying [tag], in [0, 1]. 0 when there are no errors.
  double share(MoveTag tag) =>
      totalErrors == 0 ? 0 : (counts[tag] ?? 0) / totalErrors;
}
