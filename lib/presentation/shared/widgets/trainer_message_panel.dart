// lib/presentation/shared/widgets/trainer_message_panel.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/theme/app_colors.dart';

// ── Data types ────────────────────────────────────────────────────────────────

/// Quality classification for a chess move, as evaluated by the engine.
///
/// The centipawn thresholds that map loss values to these labels are defined in
/// `habit_trainer_constants.dart` so they can be tuned from a single place.
enum MoveQuality {
  /// The played move matches or closely matches the engine's top choice.
  excellent,

  /// A reasonable move, but not the engine's top choice.
  good,

  /// A slight inaccuracy that gives the opponent a small advantage.
  inaccuracy,

  /// A significant mistake that clearly worsens the position.
  mistake,

  /// A blunder — the position deteriorates severely.
  blunder,
}

/// Maps a [MoveQuality] to its themed accent color.
extension on AppColors {
  Color forQuality(MoveQuality q) => switch (q) {
    MoveQuality.excellent => excellent,
    MoveQuality.good => good,
    MoveQuality.inaccuracy => inaccuracy,
    MoveQuality.mistake => mistake,
    MoveQuality.blunder => blunder,
  };
}

/// Carries all the information required to render one slot of [TrainerMessagePanel].
///
/// Both the Habit-1 prediction result and the Habit-2 instruction/blunder
/// warning are expressed through this class.  Pass `null` for a slot to leave
/// it empty (the panel reserves the space so the board never shifts).
class TrainerFeedbackResult {
  /// Quality label — drives the accent color and icon for this slot.
  final MoveQuality quality;

  /// Primary line of text (e.g. "Good prediction!" or "Your move lowers the
  /// evaluation by 320 cp.").
  final String title;

  /// Optional secondary line shown below [title].
  final String? subtitle;

  /// Raw centipawn delta (negative = worse for the player).  When non-null and
  /// [subtitle] is null the panel generates a default "Difference: X cp" line.
  final int? cpDelta;

  const TrainerFeedbackResult({
    required this.quality,
    required this.title,
    this.subtitle,
    this.cpDelta,
  });
}

// ── Widget ────────────────────────────────────────────────────────────────────

/// A fixed-height two-slot message panel used by trainer screens.
///
/// ```
/// ┌───────────────────────────────────────────────────┐
/// │  Slot 1  — Habit-1 result / loading indicator     │
/// │            (color driven by MoveQuality)         │
/// ├───────────────────────────────────────────────────┤
/// │  Slot 2  — Habit-2 instruction / blunder warning  │
/// │            (color driven by MoveQuality)         │
/// └───────────────────────────────────────────────────┘
/// ```
///
/// **Stable layout contract:** both slots always occupy the same vertical space
/// regardless of whether their content is null.  This keeps the chess board
/// anchored at a fixed position on screen — filling a slot never causes the
/// board to shift.
///
/// Each slot is an independent [TrainerFeedbackResult] so the caller decides
/// what meaning to attach to each position.  The typical mapping for the habit
/// trainer is:
///
/// * [slot1] → Habit-1 prediction result (opponent-guess feedback).
/// * [slot2] → Habit-2 instruction or blunder-warning feedback.
///
/// Pass `null` to either slot to render it as an empty placeholder.
class TrainerMessagePanel extends StatelessWidget {
  /// Content for the upper slot.  Pass `null` to show an empty placeholder.
  final TrainerFeedbackResult? slot1;

  /// Content for the lower slot.  Pass `null` to show an empty placeholder.
  final TrainerFeedbackResult? slot2;

  /// Horizontal padding applied around both slots.
  final double horizontalPadding;

  /// Minimum height reserved for each individual slot container.
  ///
  /// This is the key to the stable-layout contract: even when a slot is null
  /// the panel still occupies [slotMinHeight] pixels so surrounding widgets
  /// (especially the chess board) do not move.
  final double slotMinHeight;

  const TrainerMessagePanel({
    super.key,
    this.slot1,
    this.slot2,
    this.horizontalPadding = 16,
    this.slotMinHeight = 28,
  });

  // ── color helpers ──────────────────────────────────────────────────────

  /// Maps [MoveQuality] to a representative icon.
  static IconData _iconFor(MoveQuality q) => switch (q) {
    MoveQuality.excellent => Icons.check_circle_outline,
    MoveQuality.good => Icons.thumb_up_alt_outlined,
    MoveQuality.inaccuracy => Icons.warning_amber_outlined,
    MoveQuality.mistake => Icons.cancel_outlined,
    MoveQuality.blunder => Icons.dangerous_outlined,
  };

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final accentFor = context.appColors.forQuality;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Upper slot: Habit-1 prediction result.
          _SlotContainer(
            result: slot1,
            minHeight: slotMinHeight,
            accentFor: accentFor,
            iconFor: _iconFor,
          ),
          const SizedBox(height: 6),
          // Lower slot: Habit-2 instruction or blunder warning.
          _SlotContainer(
            result: slot2,
            minHeight: slotMinHeight,
            accentFor: accentFor,
            iconFor: _iconFor,
          ),
        ],
      ),
    );
  }
}

// ── Private slot widget ───────────────────────────────────────────────────────

/// Renders a single slot of [TrainerMessagePanel].
///
/// When [result] is null the slot renders as a transparent placeholder that
/// still occupies [minHeight] pixels, preserving the panel's total height.
/// An [AnimatedSwitcher] provides a smooth fade transition when content
/// appears or disappears.
class _SlotContainer extends StatelessWidget {
  final TrainerFeedbackResult? result;
  final double minHeight;
  final Color Function(MoveQuality) accentFor;
  final IconData Function(MoveQuality) iconFor;

  const _SlotContainer({
    required this.result,
    required this.minHeight,
    required this.accentFor,
    required this.iconFor,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: result == null
          // Empty placeholder — transparent box that holds the reserved height.
          ? SizedBox(key: const ValueKey('empty'), height: minHeight)
          // Filled slot — decorated container with icon + text.
          : _FilledSlot(
              key: ValueKey(result!.title),
              result: result!,
              minHeight: minHeight,
              accent: accentFor(result!.quality),
              icon: iconFor(result!.quality),
            ),
    );
  }
}

/// The decorated content rendered inside a non-null slot.
class _FilledSlot extends StatelessWidget {
  final TrainerFeedbackResult result;
  final double minHeight;
  final Color accent;
  final IconData icon;

  const _FilledSlot({
    super.key,
    required this.result,
    required this.minHeight,
    required this.accent,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // Derive the subtitle: prefer the explicit field; fall back to the cp delta
    // formatted as "Difference: X cp"; omit entirely if neither is available.
    final String? effectiveSubtitle =
        result.subtitle ??
        (result.cpDelta == null
            ? null
            : result.cpDelta! <= 0
            ? l10n.cpDifference('${result.cpDelta}')
            : l10n.cpDifference('+${result.cpDelta}'));

    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        // Accent tint blended over the surface so it reads on any theme.
        color: Color.alphaBlend(accent.withValues(alpha: 0.12), scheme.surface),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.title,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (effectiveSubtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    effectiveSubtitle,
                    style: TextStyle(
                      color: accent.withValues(alpha: 0.80),
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
