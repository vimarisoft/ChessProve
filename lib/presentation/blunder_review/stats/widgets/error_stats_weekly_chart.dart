import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:chess_prove/domain/entities/error_stats.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

/// Part 4: weekly error trend over the full local DB range. Two modes:
/// errors per game (default, independent of how much was played) and the
/// raw error count. Touching a point shows the week's games and errors.
class ErrorStatsWeeklyChart extends StatefulWidget {
  const ErrorStatsWeeklyChart({super.key, required this.snapshots});
  final List<WeeklyErrorCount> snapshots;
  @override
  State<ErrorStatsWeeklyChart> createState() => _ErrorStatsWeeklyChartState();
}

class _ErrorStatsWeeklyChartState extends State<ErrorStatsWeeklyChart> {
  int _window = 12; // default: last 12 weeks, matching StatsWeeklyChart
  /// true: errors per game; false: raw error count.
  bool _perGame = true;

  double _valueOf(WeeklyErrorCount s) =>
      _perGame ? s.errorsPerGame : s.errors.toDouble();
  List<WeeklyErrorCount> get _visible {
    if (_window == 0 || widget.snapshots.length <= _window) {
      return widget.snapshots;
    }
    return widget.snapshots.sublist(widget.snapshots.length - _window);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final data = _visible;
    if (data.isEmpty) return const SizedBox.shrink();
    final maxY =
        data.fold<double>(1, (m, s) => math.max(m, _valueOf(s))) * 1.15;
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
                  Icons.show_chart,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(l10n.weeklyTrend, style: text.labelLarge),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: Text(l10n.perGameShort),
                  selected: _perGame,
                  onSelected: (_) => setState(() => _perGame = true),
                ),
                ChoiceChip(
                  label: Text(l10n.total),
                  selected: !_perGame,
                  onSelected: (_) => setState(() => _perGame = false),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final entry in {
                  4: l10n.weeksShort(4),
                  8: l10n.weeksShort(8),
                  12: l10n.weeksShort(12),
                  0: l10n.rangeAll,
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _window == entry.key,
                    onSelected: (sel) {
                      if (sel) setState(() => _window = entry.key);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: maxY,
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) =>
                        FlLine(color: colors.outlineVariant, strokeWidth: 0.8),
                  ),
                  borderData: FlBorderData(show: false),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (spots) => [
                        for (final spot in spots)
                          LineTooltipItem(
                            _tooltipText(data[spot.x.toInt()], l10n),
                            text.labelSmall!,
                          ),
                      ],
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, _) => Text(
                          _perGame
                              ? v.toStringAsFixed(1)
                              : v.toInt().toString(),
                          style: text.labelSmall?.copyWith(fontSize: 9),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          if (i < 0 || i >= data.length) {
                            return const SizedBox.shrink();
                          }
                          final label = DateFormat(
                            'd/M',
                          ).format(data[i].weekStart.toLocal());
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(label, style: text.labelSmall),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      color: colors.error,
                      barWidth: 2.5,
                      isCurved: true,
                      curveSmoothness: 0.3,
                      dotData: FlDotData(show: data.length <= 16),
                      belowBarData: BarAreaData(
                        show: true,
                        color: colors.error.withValues(alpha: 0.08),
                      ),
                      spots: [
                        for (var i = 0; i < data.length; i++)
                          FlSpot(i.toDouble(), _valueOf(data[i])),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tooltip body: week start, games, errors and (in per-game mode) the average.
  String _tooltipText(WeeklyErrorCount s, AppLocalizations l10n) {
    final week = DateFormat('d/M').format(s.weekStart.toLocal());
    final base =
        '$week\n${l10n.gamesCount(s.games)} · ${l10n.blundersCount(s.errors)}';
    return _perGame
        ? '$base\n${l10n.perGame(s.errorsPerGame.toStringAsFixed(1))}'
        : base;
  }
}
