import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

/// Animated feedback banner shown after the user plays a move.
/// Displays an icon, title, subtitle, and action buttons.
///
/// Always shows a primary "Retry" button ([onRetry]).
/// Optionally shows a second action button below it via [onSecondAction],
/// [secondActionLabel] and [secondActionIcon] — used e.g. in the opening
/// trainer to offer "Opponent's move" alongside "Retry".
class FeedbackBannerWidget extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final double width;
  final VoidCallback onRetry;

  /// If provided, a second button is shown to the right of "Retry".
  final VoidCallback? onSecondAction;
  final String? secondActionLabel;
  final IconData secondActionIcon;

  const FeedbackBannerWidget({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.width,
    required this.onRetry,
    this.onSecondAction,
    this.secondActionLabel,
    this.secondActionIcon = Icons.arrow_forward,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasSecond = onSecondAction != null;

    return Container(
      width: width,
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Header ──────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Icon(icon, color: color, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: color.withValues(alpha: 0.85),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Action buttons ───────────────────────────────────────────────
          if (hasSecond)
            // Two buttons side by side
            Row(
              children: [
                Expanded(
                  child: _actionButton(
                    label: l10n.actionRetry,
                    icon: Icons.refresh,
                    onPressed: onRetry,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(10),
                    ),
                    dimmed: true,
                  ),
                ),
                Expanded(
                  child: _actionButton(
                    label: secondActionLabel ?? l10n.actionContinue,
                    icon: secondActionIcon,
                    onPressed: onSecondAction!,
                    borderRadius: const BorderRadius.only(
                      bottomRight: Radius.circular(10),
                    ),
                    dimmed: false,
                  ),
                ),
              ],
            )
          else
            // Single full-width retry button (original behavior)
            SizedBox(
              width: double.infinity,
              child: _actionButton(
                label: l10n.actionRetry,
                icon: Icons.refresh,
                onPressed: onRetry,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(10),
                  bottomRight: Radius.circular(10),
                ),
                dimmed: false,
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    required BorderRadius borderRadius,
    required bool dimmed,
  }) {
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: dimmed ? color.withValues(alpha: 0.7) : color,
        backgroundColor: dimmed
            ? color.withValues(alpha: 0.06)
            : color.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(borderRadius: borderRadius),
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      onPressed: onPressed,
    );
  }
}
