import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/error_stats.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/move_tags_labels.dart';

/// Bar list for the multi-valued `tacticalTheme` category, grouped by
/// [TacticalGroup]. Percentages are of [totalErrors] and may sum to >100%
/// because a move can carry several tactical themes.
class ErrorStatsTacticalSection extends StatelessWidget {
  const ErrorStatsTacticalSection({
    super.key,
    required this.totalErrors,
    required this.counts,
  });
  final int totalErrors;
  final List<TagCount> counts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    if (counts.isEmpty) return const SizedBox.shrink();

    final byGroup = <TacticalGroup, List<TagCount>>{};
    final unclassified = <TagCount>[];
    for (final c in counts) {
      if (c.tag == MoveTag.tacticalUnclassified) {
        unclassified.add(c);
        continue;
      }
      final g = c.tag.tacticalGroup;
      if (g == null || g == TacticalGroup.notEmitted) continue;
      (byGroup[g] ??= []).add(c);
    }
    final sortedGroups = TacticalGroup.values
        .where((g) => byGroup.containsKey(g))
        .toList();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  MoveTagCategory.tacticalTheme.icon,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  MoveTagCategory.tacticalTheme.label(l10n),
                  style: text.labelLarge,
                ),
                const Spacer(),
                Text(
                  l10n.basedOnBlunders(totalErrors),
                  style: text.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final group in sortedGroups) ...[
              Text(group.label(l10n) /* ... */),
              const SizedBox(height: 4),
              ..._topBars(context, byGroup[group]!, totalErrors),
              const SizedBox(height: 12),
            ],
            if (unclassified.isNotEmpty) ...[
              const Divider(height: 8),
              for (final c in unclassified)
                _BarRow(count: c, total: totalErrors, muted: true),
            ],
            const SizedBox(height: 4),
            Text(
              l10n.tacticalPercentNote,
              style: text.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Top-5 per group with an expandable tail. [total] must be the global
  /// error count, not the per-group sum: percentages are of the filtered
  /// total because a move may carry several tactical themes.
  static List<Widget> _topBars(
    BuildContext context,
    List<TagCount> list,
    int total,
  ) {
    final sorted = [...list]..sort((a, b) => b.moves.compareTo(a.moves));
    final head = sorted
        .take(5)
        .map((c) => _BarRow(count: c, total: total))
        .toList();
    if (sorted.length <= 5) return head;
    return [...head, _ExpandTail(items: sorted.skip(5).toList(), total: total)];
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({required this.count, required this.total, this.muted = false});
  final TagCount count;
  final int total;
  final bool muted;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final pct = total == 0 ? 0 : (count.moves * 100 / total).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: Text(
              count.tag.chipLabel(l10n),
              style: text.bodySmall?.copyWith(
                color: muted ? colors.onSurfaceVariant : null,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : count.moves / total,
                minHeight: 8,
                color: muted ? colors.outlineVariant : colors.primary,
                backgroundColor: colors.surfaceContainerHighest,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 64,
            child: Text(
              '${count.moves} ($pct %)',
              textAlign: TextAlign.end,
              style: text.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpandTail extends StatefulWidget {
  const _ExpandTail({required this.items, required this.total});
  final List<TagCount> items;
  final int total;
  @override
  State<_ExpandTail> createState() => _ExpandTailState();
}

class _ExpandTailState extends State<_ExpandTail> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_open) {
      return TextButton(
        onPressed: () => setState(() => _open = true),
        child: Text(l10n.moreItems(widget.items.length)),
      );
    }
    return Column(
      children: [
        for (final c in widget.items) _BarRow(count: c, total: widget.total),
        TextButton(
          onPressed: () => setState(() => _open = false),
          child: Text(l10n.showLess),
        ),
      ],
    );
  }
}
