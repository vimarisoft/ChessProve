// lib/presentation/habit_trainer/widgets/habit_trainer_start_view.dart

import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/adaptive/two_pane_body.dart';
import 'package:chess_prove/presentation/shared/board/board_widget_params.dart';
import 'package:chess_prove/presentation/shared/board/chess_board_widget.dart';
import 'package:chess_prove/presentation/shared/engine/engine_repository_provider.dart';

/// Starting screen for the habit trainer.
///
/// Shows a read-only preview of [fen], lets the player pick a side (which
/// only flips the preview's orientation — it does not start the session),
/// and the opponent's level (engine and strength in one grouped list), then
/// confirms with an explicit "Start" button via [onStart].
///
/// Kept separate from the shared `SidePickerWidget` because this screen
/// needs a live board preview and a two-step "select, then confirm" flow,
/// which does not fit the shared widget's "tap a side to start immediately"
/// contract used by other trainers.
class HabitTrainerStartView extends ConsumerStatefulWidget {
  /// FEN to preview. Also used to pre-select whichever side is to move.
  final String fen;

  /// Called when the player taps "Start" with the final selections.
  final void Function(Side side, EngineLevel level) onStart;

  const HabitTrainerStartView({
    super.key,
    required this.fen,
    required this.onStart,
  });

  @override
  ConsumerState<HabitTrainerStartView> createState() =>
      _HabitTrainerStartViewState();
}

class _HabitTrainerStartViewState extends ConsumerState<HabitTrainerStartView> {
  late Side _selectedSide;

  /// Chosen opponent level; null means the first (weakest) level of the list.
  EngineLevel? _level;

  @override
  void initState() {
    super.initState();
    _selectedSide = _turnToMove(widget.fen);
  }

  /// Side to move according to [fen], defaulting to White if the FEN cannot
  /// be parsed (e.g. transiently invalid input) rather than throwing.
  static Side _turnToMove(String fen) {
    try {
      return Chess.fromSetup(Setup.parseFen(fen)).turn;
    } catch (_) {
      return Side.white;
    }
  }

  /// Preview board side: fixed on narrow screens; on wide ones it fills the
  /// pane height (minus room for the title) up to a sensible maximum.
  static double _boardSize(bool isWide, Size pane) {
    if (!isWide) return 260;
    return math
        .min(pane.width, pane.height - 56)
        .clamp(160.0, 420.0)
        .toDouble();
  }

  /// One item per level, preceded by a disabled header for each engine group.
  static List<DropdownMenuItem<EngineLevel>> _levelItems(
    List<EngineLevel> levels,
  ) {
    final items = <DropdownMenuItem<EngineLevel>>[];
    EngineType? group;
    for (final level in levels) {
      if (level.engine != group) {
        group = level.engine;
        items.add(
          DropdownMenuItem(
            enabled: false,
            child: Text(
              group.displayName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        );
      }
      items.add(DropdownMenuItem(value: level, child: Text(level.label)));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final levels = ref.watch(opponentLevelsProvider);
    final selectedLevel = _level ?? levels.first;

    return TwoPaneBody(
      // Title and read-only preview: flips with the selected side but never
      // accepts input.
      primary: (_, isWide, size) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.habitChooseColor,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: _boardSize(isWide, size),
            child: ChessBoardWidget(
              params: BoardWidgetParams(fen: widget.fen, interactive: false),
              orientation: _selectedSide,
            ),
          ),
        ],
      ),

      // Opponent level and side selection.
      secondary: (_, _, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.opponentLevel,
            style: TextStyle(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          DropdownButton<EngineLevel>(
            value: selectedLevel,
            items: _levelItems(levels),
            onChanged: (val) {
              if (val != null) setState(() => _level = val);
            },
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SideCard(
                label: l10n.sideWhite,
                icon: '♔',
                cardColor: Colors.white,
                textColor: Colors.black,
                selected: _selectedSide == Side.white,
                onTap: () => setState(() => _selectedSide = Side.white),
              ),
              const SizedBox(width: 24),
              _SideCard(
                label: l10n.sideBlack,
                icon: '♚',
                cardColor: colorScheme.surfaceContainerHighest,
                textColor: colorScheme.onSurface,
                selected: _selectedSide == Side.black,
                onTap: () => setState(() => _selectedSide = Side.black),
              ),
            ],
          ),
        ],
      ),

      // Always-visible confirm button.
      footer: (_, _, _) => Center(
        child: ElevatedButton(
          onPressed: () => widget.onStart(_selectedSide, selectedLevel),
          child: Text(l10n.actionStart),
        ),
      ),
    );
  }
}

/// A single tappable, selectable card representing one chess side.
///
/// Same visual language as the shared side picker's card, plus a highlighted
/// border when [selected] is true, since here the player can change their
/// mind before confirming with "Start".
class _SideCard extends StatelessWidget {
  final String label;
  final String icon;
  final Color cardColor;
  final Color textColor;
  final bool selected;
  final VoidCallback onTap;

  const _SideCard({
    required this.label,
    required this.icon,
    required this.cardColor,
    required this.textColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final highlight = Theme.of(context).colorScheme.primary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 130,
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? highlight : Colors.white24,
            width: selected ? 3 : 1.5,
          ),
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
