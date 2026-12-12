// presentation/games/stats/widgets/stats_summary_card.dart
//
// Renders the global-summary block (Block 1) of the stats screen.
//
// ## What it shows
//
// ┌─────────────────────────────────────────────────────┐
// │  224 games     12 reviewed (5 %)   3 favorite       │
// │  ────────────────────────────────────────────────── │
// │  ● 110 victorias (49 %)                             │
// │  ● 45  draws   (20 %)                               │
// │  ● 69  losses  (31 %)                               │
// │  ────────────────────────────────────────────────── │
// │  Alias                                              │
// │  username1   180 games  80 %                        │
// │  username2    44 games  20 %                        │
// └─────────────────────────────────────────────────────┘
//
// ## Design
//
// Uses [Card] + [Column] with dividers.  No external dependencies beyond
// the standard Flutter SDK and the project's own [GameStats] entity.
// Colors are taken from the active [Theme] so the widget works in both
// light and dark mode without modification.

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/game_stats.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

/// Displays the global game-count summary and the per-alias breakdown.
///
/// [stats] must be a fully populated [GameStats] (not [GameStats.empty()]);
/// the parent screen is responsible for guarding against the empty state.
class StatsSummaryCard extends StatelessWidget {
  const StatsSummaryCard({super.key, required this.stats});

  final GameStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header row ──────────────────────────────────────────────
            _SectionTitle(label: l10n.summary, icon: Icons.summarize_outlined),
            const SizedBox(height: 8),

            // Total / reviewed / favorites
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _Chip(
                  label: l10n.gamesCount(stats.totalGames),
                  color: colors.primary,
                ),
                _Chip(
                  label: l10n.reviewedGamesWithPct(
                    stats.reviewedGames,
                    _pct(stats.reviewedGameRate),
                  ),
                  color: colors.secondary,
                ),
                _Chip(
                  label: l10n.favoriteGamesCount(stats.favoriteGames),
                  color: colors.tertiary,
                ),
              ],
            ),

            const Divider(height: 24),

            // ── Results ──────────────────────────────────────────────────
            _ResultRow(
              label: l10n.resultWins,
              count: stats.totalWins,
              rate: stats.winRate,
              color: _winColor(context),
            ),
            const SizedBox(height: 4),
            _ResultRow(
              label: l10n.resultDraws,
              count: stats.totalDraws,
              rate: stats.drawRate,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 4),
            _ResultRow(
              label: l10n.resultLosses,
              count: stats.totalLosses,
              rate: stats.lossRate,
              color: _lossColor(context),
            ),

            // ── Alias breakdown ──────────────────────────────────────────
            if (stats.aliasStats.isNotEmpty) ...[
              const Divider(height: 24),
              _SectionTitle(
                label: l10n.byAlias,
                icon: Icons.manage_accounts_outlined,
              ),
              const SizedBox(height: 8),
              // Maximum height of ~3 rows (~36dp each) with its own scroll.
              // If there are few aliases, everything fits without scrolling.
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 120),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: stats.aliasStats.length,
                  itemBuilder: (context, index) {
                    final a = stats.aliasStats[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              a.username,
                              style: text.bodyMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            l10n.gamesCount(a.gameCount),
                            style: text.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 48,
                            child: Text(
                              _pct(a.percentage),
                              textAlign: TextAlign.end,
                              style: text.bodyMedium?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  /// Formats a [0..1] ratio as a percentage string with no decimal places.
  static String _pct(double value) => '${(value * 100).round()} %';

  static Color _winColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.green.shade300
      : Colors.green.shade700;

  static Color _lossColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.red.shade300
      : Colors.red.shade700;
}

// ─────────────────────────────────────────────────────────────────────────────
// Private sub-widgets
// ─────────────────────────────────────────────────────────────────────────────

/// Small coloured pill label used for totals in the header row.
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
      ),
    );
  }
}

/// One row of the results table: coloured dot + label + count + percentage bar.
class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.label,
    required this.count,
    required this.rate,
    required this.color,
  });

  final String label;
  final int count;
  final double rate;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        // Coloured dot
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        // Label
        Expanded(child: Text(label, style: text.bodyMedium)),
        // Count
        Text(
          '$count',
          style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 8),
        // Percentage bar
        SizedBox(
          width: 120,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${(rate * 100).round()} %',
                style: text.bodySmall?.copyWith(color: color),
              ),
              const SizedBox(height: 2),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: rate,
                  minHeight: 6,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Small heading with an icon, used to label sub-sections within the card.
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
