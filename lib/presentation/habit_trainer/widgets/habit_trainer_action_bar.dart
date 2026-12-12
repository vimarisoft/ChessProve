// lib/presentation/habit_trainer/widgets/habit_trainer_action_bar.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

import '../habit_trainer_notifier.dart';
import '../habit_trainer_state.dart';

/// Minimum height always reserved by [HabitTrainerActionBar].
///
/// This constant ensures the chess board never shifts vertically when
/// phase-specific buttons appear or disappear: the bar is always present
/// in the layout, just transparent when empty.
const double kActionBarHeight = 64;

/// Contextual action buttons rendered below the chess board.
///
/// The bar always occupies [kActionBarHeight] pixels.  Its content changes
/// based on the current training phase:
///
/// * **[showingOpponentFeedback] + bad guess:**
///   "Show · Retry · Continue"
/// * **[showingOpponentFeedback] + good guess:**
///   *(empty — the session auto-advances)*
/// * **[showingBlunderWarning]:**
///   "Show · Retry · Continue"
/// * **[gameOver]:**
///   "Restart" full-width button
/// * **All other phases:**
///   *(empty)*
///
/// Content changes are animated with [AnimatedSwitcher] using a 250 ms fade.
class HabitTrainerActionBar extends StatelessWidget {
  final HabitTrainerState state;
  final HabitTrainer notifier;

  /// Whether the engine arrow overlay is currently visible.
  final bool showArrows;

  /// Called when the player taps the arrow toggle button.
  final VoidCallback onToggleArrows;

  const HabitTrainerActionBar({
    super.key,
    required this.state,
    required this.notifier,
    required this.showArrows,
    required this.onToggleArrows,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    Widget content = const SizedBox.shrink();

    if (state.phase == HabitTrainerPhase.habit12ShowingOpponentFeedback &&
        !state.habit1OpponentGuessCorrect) {
      // Bad Habit-1 prediction: let the player view arrows, retry, or continue.
      content = _ThreeButtonRow(
        showArrows: showArrows,
        onToggleArrows: onToggleArrows,
        onRetry: notifier.habit1Retry,
        onContinue: notifier.habit1ContinueAfterOpponentFeedback,
      );
    } else if (state.phase == HabitTrainerPhase.habit22ShowingBlunderWarning) {
      // Blunder warning: same three options but wired to Habit-2 callbacks.
      content = _ThreeButtonRow(
        showArrows: showArrows,
        onToggleArrows: onToggleArrows,
        onRetry: notifier.habit2Retry,
        onContinue: notifier.habit2ContinueAfterBlunderWarning,
      );
    } else if (state.phase == HabitTrainerPhase.gameOver) {
      content = SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.refresh),
          label: Text(l10n.actionRestart),
          style: OutlinedButton.styleFrom(foregroundColor: colorScheme.primary),
          onPressed: notifier.restart,
        ),
      );
    }

    return SizedBox(
      height: kActionBarHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          // ValueKey on phase ensures AnimatedSwitcher detects the change
          // even when the widget type stays the same (e.g. SizedBox → SizedBox).
          child: KeyedSubtree(key: ValueKey(state.phase), child: content),
        ),
      ),
    );
  }
}

// ── Private — three-button row ─────────────────────────────────────────────────

/// A row of three action buttons shared by the bad-Habit-1-prediction and
/// blunder-warning contexts.
///
/// The arrow toggle button shows [Icons.visibility_off_outlined] when arrows
/// are visible and [Icons.visibility_outlined] when hidden.
class _ThreeButtonRow extends StatelessWidget {
  final bool showArrows;
  final VoidCallback onToggleArrows;
  final VoidCallback onRetry;
  final VoidCallback onContinue;

  const _ThreeButtonRow({
    required this.showArrows,
    required this.onToggleArrows,
    required this.onRetry,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        // Toggle engine arrow overlay.
        Expanded(
          child: OutlinedButton.icon(
            icon: Icon(
              showArrows
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            label: Text(showArrows ? l10n.actionHide : l10n.arrows),
            onPressed: onToggleArrows,
          ),
        ),
        const SizedBox(width: 8),

        // Retry the current habit step (Habit 1 or Habit 2).
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.replay_outlined),
            label: Text(l10n.actionRetry),
            style: OutlinedButton.styleFrom(
              foregroundColor: colorScheme.secondary,
            ),
            onPressed: onRetry,
          ),
        ),
        const SizedBox(width: 8),

        // Proceed to the next training phase.
        Expanded(
          child: FilledButton.icon(
            icon: const Icon(Icons.play_arrow_outlined),
            label: Text(l10n.actionContinue),
            onPressed: onContinue,
          ),
        ),
      ],
    );
  }
}
