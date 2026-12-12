// presentation/games/stats/game_stats_screen.dart
//
// Full-screen statistics view for all locally imported games.
//
// ## Adaptive layout
//
// The screen uses a single [LayoutBuilder] breakpoint at 600 dp:
//
//   < 600 dp  (phone portrait / small phone landscape)
//     → SingleChildScrollView > Column
//       Blocks stacked vertically: summary → color → chart
//
//   ≥ 600 dp  (phone landscape with plenty of width, tablet any orientation)
//     → Row of two scrollable columns:
//       Left  column: summary card
//       Right column: color comparison + weekly chart
//
// This ensures the chart always has enough horizontal space to be readable
// without making the summary cards uncomfortably wide on large screens.
//
// ## State management
//
// A single [gameStatsProvider] (AsyncNotifier) drives the whole screen.
// The three states (loading / data / error) are handled in [build] with
// [AsyncValue.when].
//
// ## AppBar
//
// The AppBar follows the project's [AdaptiveMasterDetailAction] pattern:
// - "Import" action (navigates back to trigger import)
// - Overflow ⋮ always present
// A custom [_StatsAppBar] widget is used instead of the shared
// [AdaptiveMasterDetailAppBar] because this screen is not a master-detail
// layout, but it adopts the same icon + overflow convention.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:chess_prove/domain/entities/game_stats.dart';
import 'package:chess_prove/domain/use_cases/games/providers/game_stats_use_case_provider.dart';

import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/games/stats/widgets/stats_color_comparison.dart';
import 'package:chess_prove/presentation/games/stats/widgets/stats_summary_card.dart';
import 'package:chess_prove/presentation/games/stats/widgets/stats_weekly_chart.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────

/// Top-level statistics screen.
///
/// Navigated to from the Games screen via the "Statistics" AppBar action.
/// Route path: '/games/stats'  (register in your go_router configuration).
class GameStatsScreen extends ConsumerWidget {
  const GameStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(gameStatsProvider);

    return Scaffold(
      appBar: _StatsAppBar(
        // Allow the user to navigate back to the Games screen where they
        // can trigger a new import.
        onImport: () => context.pop(),
      ),
      body: statsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _ErrorView(message: e.toString()),
        data: (stats) => stats.totalGames == 0
            ? const _EmptyView()
            : _StatsBody(stats: stats),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _StatsBody — adaptive layout container
// ─────────────────────────────────────────────────────────────────────────────

/// Renders the three stats blocks in a layout adapted to the available width.
class _StatsBody extends StatelessWidget {
  const _StatsBody({required this.stats});

  final GameStats stats;

  /// Breakpoint (dp) above which we switch to a two-column layout.
  static const double _kTwoColumnBreakpoint = 600;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= _kTwoColumnBreakpoint) {
          return _TwoColumnLayout(stats: stats);
        }
        return _SingleColumnLayout(stats: stats);
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Single-column layout (phone portrait)
// ─────────────────────────────────────────────────────────────────────────────

class _SingleColumnLayout extends StatelessWidget {
  const _SingleColumnLayout({required this.stats});

  final GameStats stats;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        children: [
          const SizedBox(height: 8),
          StatsSummaryCard(stats: stats),
          StatsColorComparison(stats: stats),
          if (stats.weeklySnapshots.isNotEmpty)
            StatsWeeklyChart(snapshots: stats.weeklySnapshots),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Two-column layout (tablet / phone landscape)
// ─────────────────────────────────────────────────────────────────────────────

class _TwoColumnLayout extends StatelessWidget {
  const _TwoColumnLayout({required this.stats});

  final GameStats stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left column: global summary
        Expanded(
          flex: 1,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              children: [
                const SizedBox(height: 8),
                StatsSummaryCard(stats: stats),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        // Right column: color comparison + weekly chart
        Expanded(
          flex: 1,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              children: [
                const SizedBox(height: 8),
                StatsColorComparison(stats: stats),
                if (stats.weeklySnapshots.isNotEmpty)
                  StatsWeeklyChart(snapshots: stats.weeklySnapshots),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _StatsAppBar
// ─────────────────────────────────────────────────────────────────────────────

/// Custom AppBar for the stats screen.
///
/// Follows the project convention: a [PopupMenuButton] always present in the
/// trailing position, with the most-used action also shown as an inline icon
/// when space allows (driven by [LayoutBuilder] inside AppBar.actions).
///
/// Actions:
///   • "Import games" — navigates back to the Games screen.
///   • Always available in the overflow ⋮ menu.
class _StatsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _StatsAppBar({required this.onImport});

  final VoidCallback onImport;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return AppBar(
      title: Text(l10n.statistics),
      foregroundColor: colors.onSurface,
      iconTheme: IconThemeData(color: colors.onSurface),
      actions: [
        IconButton(
          icon: const Icon(Icons.sync),
          tooltip: l10n.actionBack,
          onPressed: onImport,
        ),
        PopupMenuButton<_StatsAction>(
          icon: const Icon(Icons.more_vert),
          tooltip: l10n.moreOptions,
          onSelected: (action) => _handleAction(context, action),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: _StatsAction.import,
              child: ListTile(
                leading: Icon(Icons.sync),
                title: Text(l10n.actionBack),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _handleAction(BuildContext context, _StatsAction action) {
    switch (action) {
      case _StatsAction.import:
        onImport();
    }
  }
}

/// Actions available in the stats AppBar overflow menu.
enum _StatsAction { import }

// ─────────────────────────────────────────────────────────────────────────────
// Empty / error views
// ─────────────────────────────────────────────────────────────────────────────

/// Shown when no games have been imported yet.
class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inbox_outlined, size: 64, color: colors.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            l10n.noGamesImported,
            style: text.titleMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.importGamesHint,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Shown when [gameStatsProvider] emits an [AsyncError].
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: colors.error),
            const SizedBox(height: 12),
            Text(l10n.errorLoadingStats, style: text.titleMedium),
            const SizedBox(height: 8),
            Text(
              message,
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
