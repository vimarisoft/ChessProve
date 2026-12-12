// presentation/games/stats/widgets/stats_weekly_chart.dart
//
// Weekly trend chart (Block 4) with two mutually exclusive views:
//
//   • Results   → stacked BarChart (wins/draws/losses per week).
//   • Victories %  → LineChart of win-rate per week, Y axis fixed 0–100 %.
//
// Only one chart is rendered at a time, which sidesteps the alignment
// problems of overlaying a LineChart on a BarChart.
//
// ## Library: fl_chart ^1.1.1
//
// ## Axes
//
//   Bar view   → left Y axis = games per week.
//   Line view  → left Y axis = win rate in % [0..100], ticks every 20 %.
//   X axis     → week start date (Monday of each ISO week, abbreviated d/M).
//
// ## Auto-selection of default range window
//
//   ≤ 4 weeks  → window = 4
//   ≤ 8 weeks  → window = 8
//   otherwise  → window = 12  (user can switch to "Todo")

import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:chess_prove/domain/entities/game_stats.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

// ─────────────────────────────────────────────────────────────────────────────
// _ChartMode
// ─────────────────────────────────────────────────────────────────────────────

/// Which chart is currently visible in [StatsWeeklyChart].
enum _ChartMode { results, winRate }

// ─────────────────────────────────────────────────────────────────────────────
// StatsWeeklyChart
// ─────────────────────────────────────────────────────────────────────────────

/// Trend chart showing results or win-rate per calendar week.
class StatsWeeklyChart extends StatefulWidget {
  const StatsWeeklyChart({super.key, required this.snapshots});

  /// Chronologically ordered weekly aggregates (oldest first).
  final List<WeeklySnapshot> snapshots;

  @override
  State<StatsWeeklyChart> createState() => _StatsWeeklyChartState();
}

class _StatsWeeklyChartState extends State<StatsWeeklyChart> {
  // ── State ─────────────────────────────────────────────────────────────────

  /// Number of most-recent weeks to display. 0 = show all.
  late int _window;

  /// Current chart view.
  _ChartMode _mode = _ChartMode.results;

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _window = _defaultWindow(widget.snapshots.length);
  }

  @override
  void didUpdateWidget(StatsWeeklyChart old) {
    super.didUpdateWidget(old);
    if (old.snapshots.length != widget.snapshots.length) {
      setState(() => _window = _defaultWindow(widget.snapshots.length));
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  static int _defaultWindow(int total) {
    if (total <= 4) return 4;
    if (total <= 8) return 8;
    return 12;
  }

  /// Visible slice of snapshots for the current window.
  List<WeeklySnapshot> get _visible {
    if (_window == 0 || widget.snapshots.length <= _window) {
      return widget.snapshots;
    }
    return widget.snapshots.sublist(widget.snapshots.length - _window);
  }

  /// Win rate of a single week in [0,1]. Guards against totalGames == 0.
  static double _winRate(WeeklySnapshot s) =>
      s.totalGames == 0 ? 0.0 : s.wins / s.totalGames;

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.snapshots.isEmpty) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final data = _visible;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Section title ────────────────────────────────────────────
            Row(
              children: [
                Icon(Icons.bar_chart, size: 16, color: colors.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(
                  l10n.weeklyTrend,
                  style: text.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // ── Range window selector ────────────────────────────────────
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in {
                    4: l10n.weeksShort(4),
                    8: l10n.weeksShort(8),
                    12: l10n.weeksShort(12),
                    0: l10n.rangeAll,
                  }.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(entry.value),
                        selected: _window == entry.key,
                        onSelected: (sel) {
                          if (sel) setState(() => _window = entry.key);
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // ── View-mode selector (mutually exclusive) ──────────────────
            Row(
              children: [
                for (final mode in _ChartMode.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(
                        mode == _ChartMode.results
                            ? l10n.results
                            : l10n.winRatePct,
                      ),
                      selected: _mode == mode,
                      onSelected: (sel) {
                        if (sel) setState(() => _mode = mode);
                      },
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // ── Legend (depends on the active view) ──────────────────────
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: switch (_mode) {
                _ChartMode.results => [
                  _LegendItem(
                    color: _winColor(context),
                    label: l10n.resultWins,
                  ),
                  _LegendItem(
                    color: colors.onSurfaceVariant.withValues(alpha: 0.5),
                    label: l10n.resultDraws,
                  ),
                  _LegendItem(
                    color: _lossColor(context),
                    label: l10n.resultLosses,
                  ),
                ],
                _ChartMode.winRate => [
                  _LegendItem(
                    color: _winRateLineColor(context),
                    label: l10n.winRatePct,
                    isLine: true,
                  ),
                ],
              },
            ),
            const SizedBox(height: 16),

            // ── Chart area ───────────────────────────────────────────────
            SizedBox(
              height: 220,
              child: switch (_mode) {
                _ChartMode.results => _buildResultsChart(context, data),
                _ChartMode.winRate => _buildWinRateChart(context, data),
              },
            ),
          ],
        ),
      ),
    );
  }

  // ── Results chart (stacked bars) ──────────────────────────────────────────

  Widget _buildResultsChart(BuildContext context, List<WeeklySnapshot> data) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final winColor = _winColor(context);
    final drawColor = colors.onSurfaceVariant.withValues(alpha: 0.5);
    final lossColor = _lossColor(context);

    final maxGames = data.fold<int>(1, (p, s) => math.max(p, s.totalGames));
    final maxY = maxGames.toDouble() * 1.15;

    return BarChart(
      BarChartData(
        maxY: maxY,
        barTouchData: BarTouchData(enabled: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: colors.outlineVariant, strokeWidth: 0.8),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            axisNameWidget: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                l10n.games,
                style: text.labelSmall?.copyWith(fontSize: 8),
              ),
            ),
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) => Text(
                value.toInt().toString(),
                style: text.labelSmall?.copyWith(fontSize: 9),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (value, meta) => _bottomLabel(value, meta, data),
            ),
          ),
        ),
        barGroups: List.generate(data.length, (i) {
          final s = data[i];
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: s.totalGames.toDouble(),
                width: _barWidth(data.length),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(3),
                ),
                rodStackItems: [
                  BarChartRodStackItem(0, s.wins.toDouble(), winColor),
                  BarChartRodStackItem(
                    s.wins.toDouble(),
                    (s.wins + s.draws).toDouble(),
                    drawColor,
                  ),
                  BarChartRodStackItem(
                    (s.wins + s.draws).toDouble(),
                    s.totalGames.toDouble(),
                    lossColor,
                  ),
                ],
              ),
            ],
          );
        }),
      ),
      duration: const Duration(milliseconds: 300),
    );
  }

  // ── Win-rate chart (line, Y fixed 0–100 %) ───────────────────────────────

  Widget _buildWinRateChart(BuildContext context, List<WeeklySnapshot> data) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final rateColor = _winRateLineColor(context);

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: 100,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 20, // gridLines every 20 %
          getDrawingHorizontalLine: (_) =>
              FlLine(color: colors.outlineVariant, strokeWidth: 0.8),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            axisNameWidget: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                l10n.resultWins,
                style: text.labelSmall?.copyWith(fontSize: 8),
              ),
            ),
            sideTitles: SideTitles(
              showTitles: true,
              interval: 20,
              reservedSize: 36,
              getTitlesWidget: (value, meta) => Text(
                '${value.round()}%',
                style: text.labelSmall?.copyWith(fontSize: 9),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (value, meta) => _bottomLabel(value, meta, data),
            ),
          ),
        ),
        lineTouchData: LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            color: rateColor,
            barWidth: 2.5,
            isCurved: data.length >= 3,
            curveSmoothness: 0.3,
            dotData: FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: rateColor.withValues(alpha: 0.08),
            ),
            spots: List.generate(
              data.length,
              (i) => FlSpot(i.toDouble(), _winRate(data[i]) * 100),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 300),
    );
  }

  // ── Shared bottom axis label builder ──────────────────────────────────────

  Widget _bottomLabel(double value, TitleMeta meta, List<WeeklySnapshot> data) {
    final idx = value.toInt();
    if (idx < 0 || idx >= data.length) return const SizedBox.shrink();
    final label = DateFormat('d/M').format(data[idx].weekStart.toLocal());
    return SideTitleWidget(
      meta: meta,
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 9),
      ),
    );
  }

  // ── color helpers ────────────────────────────────────────────────────────

  static Color _winColor(BuildContext ctx) =>
      Theme.of(ctx).brightness == Brightness.dark
      ? Colors.green.shade400
      : Colors.green.shade600;

  static Color _lossColor(BuildContext ctx) =>
      Theme.of(ctx).brightness == Brightness.dark
      ? Colors.red.shade400
      : Colors.red.shade600;

  /// Line color for the win-rate view. A different shade from [_winColor]
  /// so the line reads distinctly when both views are compared side by side.
  static Color _winRateLineColor(BuildContext ctx) =>
      Theme.of(ctx).brightness == Brightness.dark
      ? Colors.green.shade200
      : Colors.green.shade800;

  /// Dynamically narrows bars when many weeks are visible to avoid overlap.
  static double _barWidth(int count) {
    if (count <= 8) return 24;
    if (count <= 16) return 16;
    return 10;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _LegendItem
// ─────────────────────────────────────────────────────────────────────────────

/// Small legend entry: a coloured square (bar) or a horizontal line (series).
class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.isLine = false,
  });

  final Color color;
  final String label;
  final bool isLine;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLine)
          Container(
            width: 22,
            height: 2.5,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          )
        else
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        const SizedBox(width: 4),
        Text(label, style: text.labelSmall),
      ],
    );
  }
}
