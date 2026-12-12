// presentation/games/stats/widgets/stats_color_comparison.dart
//
// Renders the by-color comparison block (Block 3) of the stats screen.
//
// ## Layout
//
// Two columns side by side (White | Black), each showing:
//   • Number of games
//   • Win rate  (progress bar)
//   • W/D/L counts
//
// On very narrow viewPorts (< 320 dp) the two columns stack vertically so
// content never overflows.

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/game_stats.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

/// Displays win rates split by the color the user played.
class StatsColorComparison extends StatelessWidget {
  const StatsColorComparison({super.key, required this.stats});

  final GameStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = stats.colorStats;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionTitle(label: l10n.byColor, icon: Icons.contrast),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 320) {
                  return Column(
                    children: [
                      _ColorColumn.white(c),
                      const Divider(height: 20),
                      _ColorColumn.black(c),
                    ],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _ColorColumn.white(c)),
                      VerticalDivider(width: 24),
                      Expanded(child: _ColorColumn.black(c)),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _ColorColumn
// ─────────────────────────────────────────────────────────────────────────────

/// Statistics column for a single color (White or Black).
class _ColorColumn extends StatelessWidget {
  const _ColorColumn({
    required this.isWhite,
    required this.games,
    required this.winRate,
    required this.wins,
    required this.draws,
    required this.losses,
  });

  factory _ColorColumn.white(ColorStats c) => _ColorColumn(
    isWhite: true,
    games: c.gamesAsWhite,
    winRate: c.winRateWhite,
    wins: c.winsAsWhite,
    draws: c.drawsAsWhite,
    losses: c.lossesAsWhite,
  );

  factory _ColorColumn.black(ColorStats c) => _ColorColumn(
    isWhite: false,
    games: c.gamesAsBlack,
    winRate: c.winRateBlack,
    wins: c.winsAsBlack,
    draws: c.drawsAsBlack,
    losses: c.lossesAsBlack,
  );

  final bool isWhite;
  final int games;
  final double winRate;
  final int wins;
  final int draws;
  final int losses;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    final pieceColor = isWhite ? Colors.white : Colors.black;
    final pieceBorder = isWhite
        ? Border.all(color: colors.onSurface.withValues(alpha: 0.4))
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: pieceColor,
                shape: BoxShape.circle,
                border: pieceBorder,
                boxShadow: isWhite
                    ? [BoxShadow(color: Colors.black26, blurRadius: 2)]
                    : null,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              isWhite ? l10n.sideWhite : l10n.sideBlack,
              style: text.labelLarge,
            ),
            const Spacer(),
            Text(
              l10n.gamesCount(games),
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _StatBar(
          label: l10n.resultWins,
          value: winRate,
          valueLabel: '${(winRate * 100).round()} %',
          color: _winColor(context),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.winsDrawsLossesShort(wins, draws, losses),
          style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }

  static Color _winColor(BuildContext ctx) =>
      Theme.of(ctx).brightness == Brightness.dark
      ? Colors.green.shade300
      : Colors.green.shade700;
}

// ─────────────────────────────────────────────────────────────────────────────
// Small reusable sub-widgets
// ─────────────────────────────────────────────────────────────────────────────

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.value,
    required this.valueLabel,
    required this.color,
  });

  final String label;
  final double value;
  final String valueLabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: text.bodySmall)),
            Text(
              valueLabel,
              style: text.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 6,
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 16, color: colors.onSurfaceVariant),
        const SizedBox(width: 6),
        Text(
          label,
          style: text.labelLarge?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}
