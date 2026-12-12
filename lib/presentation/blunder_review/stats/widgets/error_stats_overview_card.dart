import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/error_stats.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

/// Part 1: total errors + reviewed rate under the current filter.
class ErrorStatsOverviewCard extends StatelessWidget {
  const ErrorStatsOverviewCard({super.key, required this.stats});
  final ErrorStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _BigNumber(
                    label: l10n.blunders,
                    value: '${stats.totalErrors}',
                    color: colors.error,
                  ),
                ),
                Container(width: 1, height: 40, color: colors.outlineVariant),
                Expanded(
                  child: _BigNumber(
                    label: l10n.reviewed,
                    value:
                        '${stats.reviewedErrors} (${(stats.reviewedRate * 100).round()} %)',
                    color: colors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _BigNumber(
                    label: l10n.games,
                    value: '${stats.totalGames}',
                    color: colors.onSurface,
                  ),
                ),
                Container(width: 1, height: 40, color: colors.outlineVariant),
                Expanded(
                  child: _BigNumber(
                    label: l10n.blundersPerGame,
                    value: stats.errorsPerGame.toStringAsFixed(1),
                    color: colors.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BigNumber extends StatelessWidget {
  const _BigNumber({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          value,
          style: text.headlineSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: text.bodySmall),
      ],
    );
  }
}
