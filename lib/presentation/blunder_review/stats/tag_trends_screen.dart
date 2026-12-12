// presentation/blunder_review/stats/tag_trends_screen.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/core/config/suggestion_config.dart';

import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/entities/error_scope.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/domain/entities/tag_comparison.dart';
import 'package:chess_prove/domain/use_cases/errors/trend_rules.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/blunder_review/stats/tag_trend_row.dart';
import 'package:chess_prove/presentation/blunder_review/stats/tag_trends_provider.dart';
import 'package:chess_prove/presentation/shared/error_actions/blunder_actions.dart';
import 'package:chess_prove/presentation/shared/error_actions/error_action_sheet.dart';
import 'package:chess_prove/presentation/shared/move_tags_labels.dart';

/// Categories offered in the selector. `origin` is left out: the scope
/// selector already expresses it.
final _categories = [
  for (final c in MoveTagCategory.values)
    if (c != MoveTagCategory.origin) c,
];

/// Compares the tag distribution of the latest errors with the previous
/// ones, for one category and scope. Tapping a tag offers to train on it or
/// view its errors; categories that cannot be trained open the viewer
/// directly.
class TagTrendsScreen extends ConsumerStatefulWidget {
  const TagTrendsScreen({super.key});

  @override
  ConsumerState<TagTrendsScreen> createState() => _TagTrendsScreenState();
}

class _TagTrendsScreenState extends ConsumerState<TagTrendsScreen> {
  ErrorScope _scope = ErrorScope.all;
  MoveTagCategory _category = MoveTagCategory.tacticalTheme;

  /// Trainer and viewer work on the whole history: the window only
  /// diagnoses.
  Future<void> _onTagTap(MoveTag tag) async {
    final l10n = AppLocalizations.of(context);
    final common = BlunderCommonCriteria(tags: {..._scope.tags, tag});
    final SheetAction? chosen;
    if (_category.isTrainable) {
      chosen = await showErrorActionSheet(
        context,
        filterLabels: tagFilterLabels(l10n, tag, _scope),
        actions: blunderActions(l10n, BlunderTrainerCriteria(common: common)),
      );
    } else {
      chosen = viewErrorsAction(l10n, common);
    }
    if (chosen == null || !mounted) return;
    context.push(chosen.route, extra: chosen.extra);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = SuggestionConfig();
    final comparison = ref.watch(tagTrendsProvider(_scope, _category));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.trendsTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<ErrorScope>(
                  segments: [
                    ButtonSegment(
                      value: ErrorScope.all,
                      label: Text(l10n.trendsScopeAll),
                    ),
                    ButtonSegment(
                      value: ErrorScope.missedOpportunities,
                      label: Text(l10n.missedOpportunity),
                    ),
                  ],
                  selected: {_scope},
                  onSelectionChanged: (s) => setState(() => _scope = s.first),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final c in _categories)
                      ChoiceChip(
                        avatar: Icon(c.icon, size: 18),
                        label: Text(c.label(l10n)),
                        selected: c == _category,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: comparison.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(l10n.errorWithDetail('$e'))),
              data: (data) => _TrendsList(
                comparison: data,
                config: config,
                category: _category,
                onTagTap: _onTagTap,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendsList extends StatelessWidget {
  const _TrendsList({
    required this.comparison,
    required this.config,
    required this.category,
    required this.onTagTap,
  });

  final TagComparison comparison;
  final SuggestionConfig config;
  final MoveTagCategory category;

  /// Called when a row is tapped.
  final void Function(MoveTag tag) onTagTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (comparison.trends.isEmpty) {
      return Center(child: Text(l10n.trendsEmpty));
    }
    final verdicts = config.highlights(comparison);
    final rows = [
      for (final (i, t) in comparison.trends.indexed)
        (trend: t, verdict: verdicts[i]),
    ];
    // Unknown depends only on the window sizes, so all rows agree.
    final smallSample = rows.first.verdict == TrendVerdict.unknown;
    final note = Theme.of(context).textTheme.bodySmall;

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            [
              l10n.trendsComparing(
                comparison.currentTotal,
                comparison.previousTotal,
              ),
              category.isTrainable
                  ? l10n.trendsTapToTrainOrView
                  : l10n.trendsTapToView,
            ].join(' '),
            style: note,
          ),
        ),
        if (smallSample)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(l10n.trendsSmallSample, style: note),
          ),
        const TagTrendHeader(),
        for (final r in rows)
          TagTrendRow(
            trend: r.trend,
            verdict: r.verdict,
            onTap: () => onTagTap(r.trend.tag),
          ),
        if (category == MoveTagCategory.tacticalTheme)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.trendsMultiValued, style: note),
          ),
      ],
    );
  }
}
