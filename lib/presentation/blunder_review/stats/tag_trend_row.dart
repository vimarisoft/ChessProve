// presentation/blunder_review/stats/widgets/tag_trend_row.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/tag_trend.dart';
import 'package:chess_prove/domain/use_cases/errors/trend_rules.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/move_tags_labels.dart';
import 'package:chess_prove/presentation/theme/app_colors.dart';

const double _columnWidth = 64;

/// Header of the trends table; its columns match [TagTrendRow].
class TagTrendHeader extends StatelessWidget {
  const TagTrendHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.labelMedium;
    Widget cell(String text) => SizedBox(
      width: _columnWidth,
      child: Text(text, style: style, textAlign: TextAlign.end),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          const Spacer(),
          cell(l10n.trendsColumnBefore),
          cell(l10n.trendsColumnNow),
          cell(l10n.trendsColumnChange),
        ],
      ),
    );
  }
}

/// One tag of the trends table: its share now and before, and the change in
/// percentage points. Worsening rows are tinted red and improving ones green;
/// [onTap] makes the row pressable.
class TagTrendRow extends StatelessWidget {
  const TagTrendRow({
    super.key,
    required this.trend,
    required this.verdict,
    this.onTap,
  });

  final TagTrend trend;
  final TrendVerdict verdict;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final comparable = verdict != TrendVerdict.unknown;
    final success = context.appColors.success;
    final error = Theme.of(context).colorScheme.error;
    final tint = switch (verdict) {
      TrendVerdict.worsening => error,
      TrendVerdict.improving => success,
      _ => null,
    };
    final percent = (trend.change * 100).round();

    final Color? color = percent < 0
        ? success
        : percent > 0
        ? error
        : null;

    Widget cell(String text, {Color? color}) => SizedBox(
      width: _columnWidth,
      child: Text(
        text,
        textAlign: TextAlign.end,
        style: color == null ? null : TextStyle(color: color),
      ),
    );

    return Material(
      color: tint?.withValues(alpha: 0.12) ?? Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  trend.tag.chipLabel(l10n),
                  style: color == null ? null : TextStyle(color: color),
                ),
              ),
              cell(
                comparable ? _percent(trend.previousShare) : '—',
                color: color,
              ),
              cell(_percent(trend.currentShare), color: color),

              cell(comparable ? _points(trend.change) : '—', color: color),
            ],
          ),
        ),
      ),
    );
  }

  static String _percent(double share) => '${(share * 100).round()} %';

  static String _points(double change) {
    final points = (change * 100).round();
    return points > 0 ? '+$points' : '$points';
  }
}
