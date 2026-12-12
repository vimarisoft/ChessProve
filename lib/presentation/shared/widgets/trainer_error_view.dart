// lib/presentation/shared/widgets/trainer_error_view.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

/// A centred error view shown when a trainer screen reaches an unrecoverable
/// error state.
///
/// Displays a red error icon, a human-readable [message], and a "Restart"
/// button that triggers [onRetry]. Typically bound to the trainer notifier's
/// `restart()` method.
///
/// Used by:
/// - [OpeningTrainerScreen]
/// - [HabitTrainerScreen]
class TrainerErrorView extends StatelessWidget {
  /// The error description shown to the user.
  final String message;

  /// Called when the user taps the retry / restart button.
  final VoidCallback onRetry;

  const TrainerErrorView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            icon: const Icon(Icons.refresh),
            label: Text(l10n.actionRestart),
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
