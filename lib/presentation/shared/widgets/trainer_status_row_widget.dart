// lib/presentation/shared/widgets/trainer_status_row_widget.dart

import 'package:material_ui/material_ui.dart';

/// A compact spinner + label row used across trainer screens to indicate that
/// a background operation is in progress (e.g. loading stats, engine thinking).
///
/// Renders a small [CircularProgressIndicator] on the left and a muted [label]
/// on the right. The widget is purely presentational — no state is managed here.
///
/// Typical usages:
/// - "Loading statistics…" while fetching opening data.
/// - "The opponent is thinking…" during the opponent's simulated pause.
/// - "Analyzing…" while Stockfish evaluates a position.
class TrainerStatusRowWidget extends StatelessWidget {
  /// The text shown next to the spinner.
  final String label;

  const TrainerStatusRowWidget({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: colorScheme.onSurface.withValues(alpha: 0.6),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
