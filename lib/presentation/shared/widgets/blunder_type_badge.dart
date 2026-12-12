// presentation/shared/widgets/blunder_type_badge.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

import 'package:chess_prove/presentation/shared/move_tags_labels.dart';
import 'package:chess_prove/presentation/shared/widgets/move_tags_view.dart';
import 'package:chess_prove/presentation/theme/app_colors.dart';

/// Compact pill badge summarizing the classification of an analyzed move:
/// the origin of the error ( MoveTag.originOwn , MoveTag.originOpponentErrorMissed, "Unclassified")
/// followed, when there is one, by the number of opponent moves in which the
/// material is lost ("In 1").
///
/// Red for own errors, orange for missed opportunities and neutral when the
/// origin is unknown. Renders nothing for moves without an origin tag.
///
/// When [interactive], tapping the badge opens a sheet with every tag.
class BlunderTypeBadge extends StatelessWidget {
  final GameMove gameMove;
  final bool interactive;
  const BlunderTypeBadge({
    super.key,
    required this.gameMove,
    this.interactive = true,
  });
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tags = gameMove.gameMoveAnnotation?.tags ?? const <MoveTag>{};
    final origin = tags.tagOf(MoveTagCategory.origin);
    if (origin == null) return const SizedBox.shrink();

    final color = switch (origin) {
      MoveTag.originOwn => context.appColors.blunder,
      MoveTag.originOpponentErrorMissed => context.appColors.lostOpportunity,
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };
    final label = [
      origin.badgeLabel(l10n),
      tags.tagOf(MoveTagCategory.materialLoss)?.badgeLabel(l10n),
    ].nonNulls.join(' · ');

    return Material(
      // Semi-transparent fill: prominent without overpowering surrounding text.
      color: color.withValues(alpha: 0.12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: color.withValues(alpha: 0.4)),
      ),
      child: InkWell(
        onTap: interactive ? () => showMoveTagsSheet(context, gameMove) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              // Hints that tapping opens the full tag list.
              if (interactive) Icon(Icons.unfold_more, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
