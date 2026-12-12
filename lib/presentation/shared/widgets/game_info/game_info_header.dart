// lib/presentation/shared/widgets/game_info/game_info_header.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';

import 'game_players_row.dart';
import 'result_badge.dart';

/// Compact, adaptive summary header for a single [Game].
///
/// Shows an always-visible anchor row — players, ratings and result — plus
/// an optional collapsible row with secondary details (speed/clock, date,
/// accuracy, opening). Tapping the anchor row toggles the secondary row via
/// a chevron, following the same collapse pattern used by
/// `OpeningStatsTableWidget` and `EnginePanelWidget`.
///
/// Secondary fields are laid out in a [Wrap], so narrow screens reflow them
/// onto extra lines instead of losing information.
///
/// [game] may be `null` (e.g. positions whose parent game hasn't been
/// resolved yet) — the widget then renders nothing, so callers don't need
/// to guard every call site.
///
/// Each optional field can be disabled per call site via `show*` flags, so
/// a screen that already displays the opening elsewhere (e.g. the opening
/// detail screen) can avoid repeating it here.
class GameInfoHeader extends StatefulWidget {
  final Game? game;
  final bool showSpeed;
  final bool showDate;
  final bool showAccuracy;
  final bool showOpening;
  final bool initiallyExpanded;

  const GameInfoHeader({
    super.key,
    required this.game,
    this.showSpeed = true,
    this.showDate = true,
    this.showAccuracy = true,
    this.showOpening = true,
    this.initiallyExpanded = false,
  });

  @override
  State<GameInfoHeader> createState() => _GameInfoHeaderState();
}

class _GameInfoHeaderState extends State<GameInfoHeader> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    if (game == null) return const SizedBox.shrink();

    final secondaryItems = _secondaryItems(context, game);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _anchorRow(context, game, secondaryItems),
          if (secondaryItems.isNotEmpty)
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 250),
              crossFadeState: _expanded
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              firstChild: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  children: secondaryItems,
                ),
              ),
              secondChild: const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }

  /// Players + result, tappable to toggle the secondary row when there is
  /// anything to show. No `InkWell` (and no chevron) when [secondaryItems]
  /// is empty — nothing to expand.
  Widget _anchorRow(
    BuildContext context,
    Game game,
    List<Widget> secondaryItems,
  ) {
    final row = Row(
      children: [
        Expanded(child: GamePlayersRow(game: game)),
        const SizedBox(width: 6),
        ResultBadge(result: game.result),
        if (secondaryItems.isNotEmpty) ...[
          const SizedBox(width: 4),
          AnimatedRotation(
            turns: _expanded ? 0.5 : 0.0,
            duration: const Duration(milliseconds: 250),
            child: Icon(
              Icons.expand_more,
              size: 20,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );

    if (secondaryItems.isEmpty) return row;
    return InkWell(
      onTap: () => setState(() => _expanded = !_expanded),
      child: row,
    );
  }

  /// Builds the secondary-row fragments, skipping any field that is
  /// disabled by the caller or whose data is missing on [game].
  List<Widget> _secondaryItems(BuildContext context, Game game) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final items = <Widget>[];

    if (widget.showSpeed) {
      items.add(Text(game.speedLabel, style: style));
    }
    if (widget.showDate) {
      items.add(Text(game.formattedDate, style: style));
    }
    if (widget.showAccuracy && game.accuracyLabel != null) {
      items.add(Text(l10n.accuracyValue(game.accuracyLabel!), style: style));
    }
    if (widget.showOpening && game.opening != null) {
      items.add(
        Text('${game.opening!.eco} · ${game.opening!.name}', style: style),
      );
    }
    return items;
  }
}
