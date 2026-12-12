// presentation/shared/widgets/move_tags_view.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';
import 'package:chess_prove/presentation/shared/move_tags_labels.dart';

/// Opens a bottom sheet listing every tag of [gameMove].
Future<void> showMoveTagsSheet(BuildContext context, GameMove gameMove) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            gameMove.moveLabel,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          MoveTagsView(tags: gameMove.gameMoveAnnotation?.tags ?? const {}),
        ],
      ),
    ),
  );
}

/// Every tag of a move grouped by [MoveTagCategory]. It iterates over the
/// enums, so new categories and tags appear without changes here.
class MoveTagsView extends StatelessWidget {
  final Set<MoveTag> tags;

  const MoveTagsView({super.key, required this.tags});

  @override
  Widget build(BuildContext context) {
    final byCategory = tags.byCategory;
    return Wrap(
      spacing: 16,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.start,
      children: [
        for (final category in MoveTagCategory.values)
          if (byCategory[category] case final categoryTags?)
            _CategoryRow(category: category, tags: categoryTags),
      ],
    );
  }
}

/// A category header (icon + label) followed by its tags as chips.
class _CategoryRow extends StatelessWidget {
  final MoveTagCategory category;
  final Set<MoveTag> tags;

  const _CategoryRow({required this.category, required this.tags});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    // Enum order keeps related tags together (e.g. tactical groups).
    final sorted = tags.toList()..sort((a, b) => a.index.compareTo(b.index));

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(category.icon, size: 16, color: muted),
              const SizedBox(width: 6),
              Text(
                category.label(l10n),
                style: theme.textTheme.labelMedium?.copyWith(color: muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final tag in sorted)
                Chip(
                  label: Text(tag.chipLabel(l10n)),
                  labelStyle: theme.textTheme.labelSmall?.copyWith(
                    color: tag.highlighted
                        ? theme.colorScheme.onTertiaryContainer
                        : null,
                  ),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: tag.highlighted
                      ? theme.colorScheme.tertiaryContainer
                      : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
