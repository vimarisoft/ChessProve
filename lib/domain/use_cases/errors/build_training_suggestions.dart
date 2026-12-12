// domain/use_cases/errors/build_training_suggestions.dart

import 'dart:developer';

import 'package:chess_prove/core/config/suggestion_config.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/entities/error_scope.dart';
import 'package:chess_prove/domain/entities/home_action.dart';
import 'package:chess_prove/domain/entities/home_message.dart';
import 'package:chess_prove/domain/entities/home_target.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/domain/entities/tag_comparison.dart';
import 'package:chess_prove/domain/entities/tag_trend.dart';
import 'package:chess_prove/domain/use_cases/errors/compare_tag_stats.dart';
import 'package:chess_prove/domain/use_cases/errors/trend_rules.dart';

/// Categories whose tags can be trained with the blunder trainer.
final _trainableCategories = {
  for (final c in MoveTagCategory.values)
    if (c.isTrainable) c,
};

/// Habit tags reported only as information when they get worse.
const _habitTags = {
  MoveTag.lossInOneMove,
  MoveTag.clockCritical,
  MoveTag.clockLow,
  MoveTag.thinkInstant,
  MoveTag.thinkLong,
};

/// Tags that are valid statistics but not something to train as a tactic.
const _notSuggested = {MoveTag.tacticalCastling};

final _habitCategories = {for (final tag in _habitTags) tag.category};

/// Turns the recent error statistics into home actions:
///  - trainable tags that are frequent or getting worse (one card per tag
///    and scope, with a button to the trainer),
///  - habits that got worse (informational),
///  - the biggest improvement among trainer tags and the biggest among
///    habits (informational, always last)".
///
/// Trainer cards are ordered by priority: worsening before frequent, own
/// errors before missed opportunities, then by strength.
class BuildTrainingSuggestions {
  BuildTrainingSuggestions({
    required this.compareTagStats,
    required this.config,
  });

  final CompareTagStats compareTagStats;
  final SuggestionConfig config;

  Future<List<HomeAction>> call() async {
    final (all, missed, habits) = await (
      compareTagStats(scope: ErrorScope.all, categories: _trainableCategories),
      compareTagStats(
        scope: ErrorScope.missedOpportunities,
        categories: _trainableCategories,
      ),
      compareTagStats(scope: ErrorScope.all, categories: _habitCategories),
    ).wait;
    // import 'dart:developer';
    for (final (name, c) in [
      ('all', all),
      ('missed', missed),
      ('habits', habits),
    ]) {
      final byChange = [...c.trends]
        ..sort((a, b) => a.change.compareTo(b.change));
      String fmt(TagTrend t) =>
          '${t.tag.name} ${t.previousCount}->${t.currentCount} '
          '(${(t.change * 100).toStringAsFixed(1)})';
      log(
        '$name ${c.currentTotal}/${c.previousTotal} '
        'best: ${byChange.take(2).map(fmt).toList()} '
        'worst: ${byChange.reversed.take(2).map(fmt).toList()}',
      );
    }
    final suggestions = [
      ..._tagSuggestions(ErrorScope.all, all),
      ..._tagSuggestions(ErrorScope.missedOpportunities, missed),
    ]..sort(_byPriority);

    final improvements = [
      _bestImprovement({
        ErrorScope.all: all,
        ErrorScope.missedOpportunities: missed,
      }),
      _bestImprovement({ErrorScope.all: habits}, only: _habitTags),
    ];
    return [
      for (final s in suggestions) HomeAction(s, _trainerTarget(s)),
      for (final h in _worsenedHabits(habits)) HomeAction(h),
      for (final i in improvements.nonNulls) HomeAction(i),
    ];
  }

  // ── Tag suggestions ──────────────────────────────────────────────────────
  List<TagSuggestionMessage> _tagSuggestions(
    ErrorScope scope,
    TagComparison comparison,
  ) {
    if (comparison.currentTotal < config.minCurrentSample) return const [];
    final trends = [
      for (final trend in comparison.trends)
        if (!_notSuggested.contains(trend.tag)) trend,
    ];
    final frequent = _mostFrequentTags(trends);
    return [
      for (final trend in trends)
        if (_reasons(comparison, trend, frequent) case final reasons
            when reasons.isNotEmpty)
          TagSuggestionMessage(scope: scope, reasons: reasons, trend: trend),
    ];
  }

  Set<SuggestionReason> _reasons(
    TagComparison comparison,
    TagTrend trend,
    Set<MoveTag> frequent,
  ) => {
    if (frequent.contains(trend.tag)) SuggestionReason.frequent,
    if (_isWorsening(comparison, trend)) SuggestionReason.worsening,
  };

  /// The most frequent tag of each category, if it has enough weight.
  /// Trends come sorted by frequency, so the first of a category wins.
  Set<MoveTag> _mostFrequentTags(List<TagTrend> trends) {
    final top = <MoveTagCategory, TagTrend>{};
    for (final trend in trends) {
      top.putIfAbsent(trend.tag.category, () => trend);
    }
    return {
      for (final t in top.values)
        if (t.currentCount >= config.minTagOccurrences &&
            t.currentShare >= config.frequentShare)
          t.tag,
    };
  }

  /// Trainer on the whole history: the window only diagnoses, it does not
  /// restrict the positions to train.
  TrainBlundersTarget _trainerTarget(TagSuggestionMessage suggestion) =>
      TrainBlundersTarget(
        BlunderTrainerCriteria(
          common: BlunderCommonCriteria(
            tags: {...suggestion.scope.tags, suggestion.trend.tag},
          ),
        ),
      );

  static int _byPriority(TagSuggestionMessage a, TagSuggestionMessage b) {
    final byRank = _rank(a).compareTo(_rank(b));
    return byRank != 0 ? byRank : _strength(b).compareTo(_strength(a));
  }

  /// 0 worsening/all, 1 worsening/missed, 2 frequent/all, 3 frequent/missed.
  static int _rank(TagSuggestionMessage m) =>
      (m.reasons.contains(SuggestionReason.worsening) ? 0 : 2) + m.scope.index;

  static double _strength(TagSuggestionMessage m) =>
      m.reasons.contains(SuggestionReason.worsening)
      ? m.trend.change
      : m.trend.currentShare;

  // ── Habits and improvement ───────────────────────────────────────────────

  List<HabitMessage> _worsenedHabits(TagComparison comparison) {
    final worsened = [
      for (final trend in comparison.trends)
        if (_habitTags.contains(trend.tag) && _isWorsening(comparison, trend))
          trend,
    ]..sort((a, b) => b.change.compareTo(a.change));
    return [for (final trend in worsened) HabitMessage(trend)];
  }

  /// The tag with the biggest drop in share across [comparisons], limited to
  /// [only] when given.
  ImprovementMessage? _bestImprovement(
    Map<ErrorScope, TagComparison> comparisons, {
    Set<MoveTag>? only,
  }) {
    ImprovementMessage? best;
    for (final MapEntry(key: scope, value: comparison) in comparisons.entries) {
      for (final trend in comparison.trends) {
        if (_notSuggested.contains(trend.tag)) continue;
        if (only != null && !only.contains(trend.tag)) continue;
        if (!_isImproving(comparison, trend)) continue;
        if (best == null || trend.change < best.trend.change) {
          best = ImprovementMessage(scope: scope, trend: trend);
        }
      }
    }
    return best;
  }

  // ── Thresholds ───────────────────────────────────────────────────────────

  bool _isWorsening(TagComparison c, TagTrend t) =>
      config.verdict(c, t) == TrendVerdict.worsening;

  bool _isImproving(TagComparison c, TagTrend t) =>
      config.verdict(c, t) == TrendVerdict.improving;
}
