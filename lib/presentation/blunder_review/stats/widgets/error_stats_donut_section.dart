import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/error_stats.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/move_tags_labels.dart';

/// Donut + legend for a single mono-valued category. Categories are mono-valued
/// from the classifier's point of view (origin, materialLoss, advantage,
/// clockSituation, thinkTime, endgameType) so slices always sum to the total
/// of tagged moves in that category.
class ErrorStatsDonutSection extends StatelessWidget {
  const ErrorStatsDonutSection({
    super.key,
    required this.category,
    required this.counts,
  });
  final MoveTagCategory category;
  final List<TagCount> counts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final total = counts.fold<int>(0, (s, c) => s + c.moves);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(category.icon, size: 16, color: colors.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(category.label(l10n), style: text.labelLarge),
              ],
            ),
            const SizedBox(height: 12),
            if (counts.isEmpty)
              Text(l10n.noData, style: text.bodySmall)
            else if (counts.length == 1)
              // Degenerate 100% case: a donut adds nothing. Show only the
              // legend row so the user still sees the value and the count.
              _LegendRow(count: counts.first, total: total)
            else
              SizedBox(
                height: 140,
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: PieChart(
                        PieChartData(
                          centerSpaceRadius: 30,
                          sectionsSpace: 1,
                          sections: [
                            for (var i = 0; i < counts.length; i++)
                              PieChartSectionData(
                                value: counts[i].moves.toDouble(),
                                color: _sliceColor(context, i, counts[i].tag),
                                radius: 40,
                                showTitle: false,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < counts.length; i++)
                            _LegendRow(
                              count: counts[i],
                              total: total,
                              color: _sliceColor(context, i, counts[i].tag),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// `unknown`/`unclassified` sentinels get a neutral gray so they stand out
  /// as "not classified" rather than as a real category value.
  static Color _sliceColor(BuildContext context, int index, MoveTag tag) {
    if (tag.name.contains('Unclassified') ||
        tag.name.contains('Undetermined') ||
        tag.name.contains('Unknown') ||
        tag.name.contains('None')) {
      return Theme.of(context).colorScheme.outlineVariant;
    }
    final palette = [
      Theme.of(context).colorScheme.primary,
      Theme.of(context).colorScheme.error,
      Colors.orange,
      Colors.teal,
      Colors.purple,
      Colors.brown,
    ];
    return palette[index % palette.length];
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.count, required this.total, this.color});
  final TagCount count;
  final int total;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final pct = total == 0 ? 0 : (count.moves * 100 / total).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          if (color != null)
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          if (color != null) const SizedBox(width: 6),
          Expanded(
            child: Text(
              count.tag.chipLabel(l10n),
              style: text.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            '${count.moves} ($pct %)',
            style: text.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
