// presentation/shared/widgets/improvement_list_item.dart

import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/opening_improvement_move.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';
import 'package:chess_prove/presentation/shared/extensions/opening_improvement_move_extensions.dart';
import 'package:chess_prove/presentation/shared/widgets/static_chess_board_widget.dart';
import 'package:chess_prove/presentation/theme/app_colors.dart';

// ── ImprovementListItem ───────────────────────────────────────────────────────

/// A single row in any opening improvement list.
///
/// Used both in [OpeningImprovementScreen] (the dedicated improvement list with
/// selection highlight and navigation) and in [_GameCard] inside [GamesScreen]
/// (the per-game summary, where [isSelected] is always false).
///
/// ## Title row
///
/// Move notation (e.g. "15. Re8") in monospace bold, a color badge (♔/♚),
/// and an occurrence counter ("×3") when the position appeared more than once.
///
/// ## Subtitle (up to two lines)
///
/// - **ECO line** — "B45 · Sicilian, Taimanov" (primary info; placed first so
///   text overflow truncates the win% line before the ECO code).
/// - **Win% line** — "52.1%  →  61.3% (Nf3)" or "Optimal move" 52.1%".
///
/// The ECO line is omitted when neither [displayEco] nor [displayName] is
/// available (position outside the ECO opening tree).
///
/// ## Trailing badge
///
/// When the move is suboptimal, a coloured "+X.X%" badge shows the potential
/// win-rate improvement. When optimal, a green check icon is shown instead.
/// The badge color scales with severity: red > 10 pp, orange 5–10 pp,
/// green ≤ 5 pp.
///
/// ## Selection highlight (tablet only)
///
/// When [isSelected] is `true`, the tile background is tinted with the theme's
/// surface-variant color to indicate that this item is currently shown in the
/// detail panel.
class ImprovementListItem extends StatelessWidget {
  final OpeningImprovementMove item;
  final bool isSelected;
  final VoidCallback onTap;

  const ImprovementListItem({
    super.key,
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final marginPct = (item.margin * 100).toStringAsFixed(1);
    //final marginPctVal=(item.bestWinPct / item.playedWinPct -1 )*100;
    //final marginPct = marginPctVal.toStringAsFixed(1);
    final playedPct = (item.playedWinPct * 100).toStringAsFixed(1);
    final bestPct = (item.bestWinPct * 100).toStringAsFixed(1);
    final cs = Theme.of(context).colorScheme;

    final marginColor = item.margin > 0.5
        ? Theme.of(context).colorScheme.error
        : item.margin > 0.2
        ? context.appColors.warning
        : context.appColors.success;

    final ecoParts = <String>[
      if (item.displayEco != null) item.displayEco!,
      if (item.displayName != null) item.displayName!,
    ];
    final ecoLine = ecoParts.isEmpty ? null : ecoParts.join(' · ');

    final winLine = item.isOptimal
        ? l10n.optimalMovePct(playedPct)
        : '$playedPct%  →  $bestPct% (${item.bestMoveSan})';

    return ListTile(
      tileColor: isSelected ? cs.surfaceContainerHighest : null,
      leading: SizedBox(
        width: 48,
        height: 48,
        child: StaticChessBoardWidget(
          fen: item.fenBefore,
          orientation: item.userIsWhite ? Side.white : Side.black,
          sizeFactor: 0.12,
        ),
      ),
      title: Wrap(
        children: [
          Text(
            item.fullMoveNotation,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            item.userIsWhite
                ? DisplayStrings.whiteSide(l10n)
                : DisplayStrings.blackSide(l10n),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          if (item.occurrences > 1)
            Text(
              '×${item.occurrences}',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ecoLine != null)
            Text(
              ecoLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: cs.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          Text(
            winLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: item.isOptimal
                  ? context.appColors.success
                  : cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
      trailing: item.isOptimal
          ? Icon(Icons.check_circle, color: context.appColors.success)
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: marginColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: marginColor.withValues(alpha: 0.4)),
              ),
              child: Text(
                '${DisplayStrings.triangleUpThick} $marginPct %',
                style: TextStyle(
                  color: marginColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
      onTap: onTap,
    );
  }
}
/*
// ── color badge ──────────────────────────────────────────────────────────────

/// Small badge showing the king symbol (♔ or ♚) for the side the user played.
///
/// The background is white for the white pawn and near-black for the black
/// king, with a border that adapts to the current theme outline color.
class _ColorBadge extends StatelessWidget {
  final bool userIsWhite;
  const _ColorBadge({required this.userIsWhite});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: userIsWhite ?Colors.grey[500] :  Colors.grey[500] ,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Text(/*black pawn*/'♟' ,
       // userIsWhite ?  /*white pawn*/'♙':/*black pawn*/'♟' ,
        style: TextStyle(
          fontSize: 14,
          color: userIsWhite ? Colors.white: Colors.black ,
          //color: userIsWhite ? Colors.black: Colors.white ,
          
          backgroundColor: userIsWhite ? Colors.black: Colors.white ,
        ),
      ),
    );
  }
}
*/
