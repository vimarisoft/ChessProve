// presentation/blunder_trainer/blunder_trainer_results_widget.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/adaptive/two_pane_body.dart';

import 'blunder_trainer_notifier.dart';
import 'blunder_trainer_state.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerResultsWidget
// ─────────────────────────────────────────────────────────────────────────────

/// Session summary shown during [BlunderTrainerPhase.results].
///
/// Displays three categories of statistics gathered during the session:
///
/// - **Overall**: total positions seen + global accuracy percentage.
/// - **Error detection**: how many actual errors the user correctly identified.
/// - **Non-error discrimination**: how many correct moves the user correctly
///   judged as non-errors (measures the false-positive rate).
///
/// Offers two exit actions:
/// - "New session" → [BlunderTrainerNotifier.restart] (back to criteria).
/// - "Exit" → `context.go('/')`, returning to the home route.
///
/// ## Navigation strategy
///
/// [BlunderTrainerScreen] is typically reached via `context.go(...)`, which
/// *replaces* the navigation stack rather than pushing onto it. As a result
/// there may be no page left below this one, and [Navigator.of(context).pop]
/// would trigger
/// `AssertionError: 'currentConfiguration.isNotEmpty'` from go_router
/// (popping the last page off the stack). Using `context.go('/')` — the same
/// pattern already used by the criteria and results AppBars' back arrows —
/// avoids this regardless of how the screen was reached.
///
/// ## Layout
///
/// Built on [TwoPaneBody]: on wide screens the header sits beside the stat
/// cards and the action buttons stay pinned at the bottom; on narrow screens
/// everything stacks in one scrollable column.
///
/// ## Visual design
///
/// Each statistic row uses a coloured accuracy bar (similar to a linear
/// progress indicator) so the user gets an immediate visual summary without
/// having to parse numbers. The color transitions from red (low accuracy) to
/// green (high accuracy) using HSL interpolation.
class BlunderTrainerResultsWidget extends ConsumerWidget {
  const BlunderTrainerResultsWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(blunderTrainerProvider);
    final notifier = ref.read(blunderTrainerProvider.notifier);
    final stats = state.stats;
    final theme = Theme.of(context);

    return TwoPaneBody(
      // ── Header ────────────────────────────────────────────────────────
      primary: (_, _, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.emoji_events_rounded,
            size: 56,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.sessionCompleted,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.positionsAnalyzed(stats.seen),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),

      // ── Stats cards + motivational message ────────────────────────────
      secondary: (_, _, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatCard(
            icon: Icons.track_changes_rounded,
            label: l10n.overallAccuracy,
            detail: l10n.positionsCount(stats.seen),
            accuracy: stats.overallAccuracy,
          ),
          const SizedBox(height: 12),
          _StatCard(
            icon: Icons.crisis_alert,
            label: l10n.blundersDetected,
            detail: l10n.blundersRecognized(
              stats.errorsCorrect,
              stats.errorsShown,
            ),
            accuracy: stats.errorAccuracy,
          ),
          const SizedBox(height: 12),
          _StatCard(
            icon: Icons.check_circle_outline,
            label: l10n.correctMoves,
            detail: l10n.correctMovesRecognized(
              stats.nonErrorsCorrect,
              stats.nonErrorsShown,
            ),
            accuracy: stats.nonErrorAccuracy,
          ),
          const SizedBox(height: 32),
          _MotivationalMessage(overallAccuracy: stats.overallAccuracy),
        ],
      ),

      // ── Action buttons ────────────────────────────────────────────────
      footer: (_, isWide, _) => _ActionButtons(
        isWide: isWide,
        onNewSession: notifier.restart,
        onExit: () => context.go('/'),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _ActionButtons
// ─────────────────────────────────────────────────────────────────────────────

/// "New session" and "Exit" buttons: stacked and full-width on narrow
/// screens, side by side and centred on wide ones.
class _ActionButtons extends StatelessWidget {
  final bool isWide;
  final VoidCallback onNewSession;
  final VoidCallback onExit;

  const _ActionButtons({
    required this.isWide,
    required this.onNewSession,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final newSession = FilledButton.icon(
      icon: const Icon(Icons.replay_rounded),
      label: Text(l10n.newSession),
      onPressed: onNewSession,
    );
    final exit = OutlinedButton.icon(
      icon: const Icon(Icons.exit_to_app_rounded),
      label: Text(l10n.actionExit),
      onPressed: onExit,
    );

    if (isWide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [newSession, const SizedBox(width: 12), exit],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [newSession, const SizedBox(height: 12), exit],
    );
  }
}
// ─────────────────────────────────────────────────────────────────────────────
// _StatCard
// ─────────────────────────────────────────────────────────────────────────────

/// A single statistic display card with an icon, label, detail text, accuracy
/// percentage, and a coloured progress bar.
///
/// The bar color interpolates from red (0%) through orange (50%) to green
/// (100%) in HSL space to give an immediate visual impression of performance.
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String detail;

  /// Accuracy as a value from 0 to 100.
  final double accuracy;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.detail,
    required this.accuracy,
  });

  /// Maps [accuracy] (0–100) to an HSL color: red at 0%, green at 100%.
  Color _barColor(BuildContext context) {
    // HSL hue: 0 = red, 120 = green. Clamp to [0, 100] for safety.
    final clamped = accuracy.clamp(0.0, 100.0);
    final hue = clamped * 1.2; // 0 → 0°, 100 → 120°
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return HSLColor.fromAHSL(1.0, hue, 0.7, isDark ? 0.45 : 0.40).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final barColor = _barColor(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header row ──────────────────────────────────────────────────
          Row(
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${accuracy.toStringAsFixed(0)}%',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // ── Detail text ──────────────────────────────────────────────────
          Text(
            detail,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),

          // ── Accuracy bar ─────────────────────────────────────────────────
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: accuracy / 100,
              minHeight: 8,
              backgroundColor: theme.colorScheme.outlineVariant,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _MotivationalMessage
// ─────────────────────────────────────────────────────────────────────────────

/// A short contextual message based on the overall accuracy.
///
/// Encourages the user regardless of the result while setting realistic
/// expectations about what the score means for their chess improvement.
class _MotivationalMessage extends StatelessWidget {
  final double overallAccuracy;

  const _MotivationalMessage({required this.overallAccuracy});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final message = switch (overallAccuracy) {
      >= 90 => l10n.resultsMessageExcellent,
      >= 70 => l10n.resultsMessageGood,
      >= 50 => l10n.resultsMessageOnTrack,
      _ => l10n.resultsMessageKeepPracticing,
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
          fontStyle: FontStyle.italic,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
