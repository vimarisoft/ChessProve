import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/data/repositories/error_stats_repository_provider.dart';

import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/error_stats.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/blunder_review/blunder_filter_sheet.dart';
import 'package:chess_prove/presentation/blunder_review/blunder_review_notifier.dart';

import 'widgets/error_stats_donut_section.dart';
import 'widgets/error_stats_overview_card.dart';
import 'widgets/error_stats_tactical_section.dart';
import 'widgets/error_stats_weekly_chart.dart';

class BlunderStatsScreen extends ConsumerStatefulWidget {
  const BlunderStatsScreen({super.key});

  @override
  ConsumerState<BlunderStatsScreen> createState() => _BlunderStatsScreenState();
}

class _BlunderStatsScreenState extends ConsumerState<BlunderStatsScreen> {
  AsyncValue<ErrorStats> _stats = const AsyncValue.loading();

  /// Monotonic id: guards against out-of-order completions when the filter
  /// changes faster than a query batch completes.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    // Initial load with the filter currently active in the review list. The
    // stats screen shares `blunderReviewProvider` so both screens always
    // agree on which errors they are looking at.
    _load(ref.read(blunderReviewProvider).filter.common);
  }

  Future<void> _load(BlunderCommonCriteria criteria) async {
    final id = ++_requestId;
    setState(() => _stats = const AsyncValue.loading());
    try {
      final repository = ref.read(errorStatsRepositoryProvider);
      final result = await repository.errorStats(criteria);
      if (!mounted || id != _requestId) return;
      setState(() => _stats = AsyncValue.data(result));
    } catch (e, st) {
      if (!mounted || id != _requestId) return;
      setState(() => _stats = AsyncValue.error(e, st));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Reload whenever the shared filter changes. `select` narrows the
    // subscription so unrelated notifier changes (sort order, etc.) do not
    // trigger a reload.
    ref.listen(blunderReviewProvider.select((s) => s.filter.common), (
      prev,
      next,
    ) {
      if (prev != next) _load(next);
    });

    final filter = ref.watch(blunderReviewProvider).filter.common;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.blunderStatsTitle),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: filter.activeFilterCount > 0,
              label: Text('${filter.activeFilterCount}'),
              child: const Icon(Icons.filter_list),
            ),
            tooltip: l10n.filters,
            // BlunderFilterSheet writes to blunderReviewProvider; the
            // ref.listen above turns that into a reload here, so both
            // screens stay in sync without extra plumbing.
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (_) => const BlunderFilterSheet(),
            ),
          ),
        ],
      ),
      body: _stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(l10n.errorWithDetail('$e'))),
        data: (stats) => stats.totalErrors == 0
            ? const _EmptyView()
            : _StatsBody(stats: stats),
      ),
    );
  }
}

class _StatsBody extends StatelessWidget {
  const _StatsBody({required this.stats});
  final ErrorStats stats;

  @override
  Widget build(BuildContext context) {
    // Categories are known via the entity, not via a presentation-side list.
    // `tacticalTheme` is rendered by a dedicated widget (multi-valued).
    final donutCategories = stats.categoryStats.keys
        .where((c) => c != MoveTagCategory.tacticalTheme)
        .toList();

    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 600;
        final donuts = <Widget>[
          for (final cat in donutCategories)
            ErrorStatsDonutSection(
              category: cat,
              counts: stats.categoryStats[cat] ?? const [],
            ),
        ];
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            children: [
              const SizedBox(height: 8),
              ErrorStatsOverviewCard(stats: stats),
              if (wide)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Wrap(spacing: 6, runSpacing: 6, children: donuts),
                )
              else
                ...donuts,
              ErrorStatsTacticalSection(
                totalErrors: stats.totalErrors,
                counts:
                    stats.categoryStats[MoveTagCategory.tacticalTheme] ??
                    const [],
              ),
              if (stats.weeklyTrend.isNotEmpty)
                ErrorStatsWeeklyChart(snapshots: stats.weeklyTrend),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.inbox_outlined,
          size: 64,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 12),
        Text(AppLocalizations.of(context).noBlundersForFilter),
      ],
    ),
  );
}
