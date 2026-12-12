import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

/// A reusable side-selection widget shown at the start of any trainer screen.
///
/// Renders two tappable cards — one for White and one for Black — and invokes
/// [onPick] with the chosen [Side].
///
/// Used by:
/// - [OpeningTrainerScreen]
class SidePickerWidget extends StatelessWidget {
  /// Called when the user taps a side card.
  final void Function(Side side) onPick;

  /// Heading text shown above the two side cards.
  ///
  /// Defaults to the generic Spanish prompt used by most trainers.
  final String? title;

  const SidePickerWidget({super.key, required this.onPick, this.title});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title ?? l10n.chooseColorToTrain,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 32),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SideButton(
                label: l10n.sideWhite,
                icon: '♔',
                cardColor: Colors.white,
                textColor: Colors.black,
                onTap: () => onPick(Side.white),
              ),
              const SizedBox(width: 24),
              _SideButton(
                label: l10n.sideBlack,
                icon: '♚',
                cardColor: colorScheme.surfaceContainerHighest,
                textColor: colorScheme.onSurface,
                onTap: () => onPick(Side.black),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Private button ────────────────────────────────────────────────────────────

/// A single tappable card representing one chess side.
///
/// Displays a large Unicode chess king symbol above a label.
/// The card decorates itself with a subtle shadow and border so it
/// stands out on any background color.
///
/// This widget is intentionally private to this file: it is a pure layout
/// detail of [SidePickerWidget] and has no standalone use.
class _SideButton extends StatelessWidget {
  /// Text label shown beneath the king icon (e.g. "White").
  final String label;

  /// Unicode chess king glyph used as the card's main visual (♔ or ♚).
  final String icon;

  /// Fill color of the card. Contrasts with the board so each side is
  /// immediately recognizable (white fill for White, dark surface for Black).
  final Color cardColor;

  /// color applied to both the icon and the label text.
  final Color textColor;

  /// Callback fired when the user taps this card.
  final VoidCallback onTap;

  const _SideButton({
    required this.label,
    required this.icon,
    required this.cardColor,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 130,
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white24, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Colors.black45,
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(icon, style: TextStyle(fontSize: 48, color: textColor)),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: textColor,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
