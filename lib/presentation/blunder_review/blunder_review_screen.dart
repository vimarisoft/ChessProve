// presentation/blunder/blunder_review_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/blunder_review_filter.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/providers/reviewed_moves_provider.dart';
import 'package:chess_prove/presentation/shared/extensions/move_error_extensions.dart';
import 'package:chess_prove/presentation/shared/widgets/game_info/game_players_row.dart';
import 'package:chess_prove/presentation/theme/app_colors.dart';

import '../../../domain/entities/game_move.dart';
import '../shared/adaptive/adaptive_master_detail.dart';
import '../shared/extensions/display_extensions.dart';
import '../shared/widgets/blunder_type_badge.dart';
import 'blunder_app_bar_actions.dart';
import 'blunder_detail_body.dart';

import 'blunder_review_notifier.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderReviewScreen
// ─────────────────────────────────────────────────────────────────────────────

/// Entry-point screen for the blunder review feature.
///
/// Presents the full list of annotated blunders and missed opportunities
/// imported from Lichess, and allows the user to review each one interactively
/// on a chess board.
///
/// ## Adaptive layout
///
/// Layout is delegated entirely to [AdaptiveMasterDetail]:
///
/// - **Phone** (width < [kTabletBreakpoint]): master list only; tapping an
///   item pushes [_PhoneDetailScreen] (managed internally by
///   [AdaptiveMasterDetail]) which shows [BlunderDetailBody] and the unified
///   AppBar with all actions.
/// - **Tablet** (width ≥ [kTabletBreakpoint]): master list and board panel
///   side by side; selecting an item updates the detail panel in-place without
///   any navigation.
///
/// ## AppBar actions
///
/// All board-related actions live in the shared [AdaptiveMasterDetailAppBar]
/// built by [buildBlunderAppBarActions].
///
/// Opens with [initialCriteria] applied when it comes from a suggestion.

class BlunderReviewScreen extends ConsumerStatefulWidget {
  /// Filters applied when the screen opens. `null` shows every error.
  final BlunderCommonCriteria? initialCriteria;

  const BlunderReviewScreen({super.key, this.initialCriteria});

  @override
  ConsumerState<BlunderReviewScreen> createState() =>
      _BlunderReviewScreenState();
}

class _BlunderReviewScreenState extends ConsumerState<BlunderReviewScreen> {
  @override
  void initState() {
    super.initState();
    final criteria = widget.initialCriteria;
    if (criteria == null) return;
    // Applied after the first frame: providers cannot change while building.
    // If the load finishes first, applyFilter re-derives the list; if not,
    // the load applies the filter itself.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(blunderReviewProvider.notifier)
          .applyFilter(BlunderReviewFilter(common: criteria));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(blunderReviewProvider);
    state.filteredItems.map(
      (item) => debugPrint(
        "game move en state del screen master detail: ${item.hashCode}",
      ),
    );

    final isLoading = state.status == BlunderListStatus.loading;
    final hasError = state.status == BlunderListStatus.error;

    return AdaptiveMasterDetail<GameMove, GameMove>.list(
      // ── AppBar ───────────────────────────────────────────────────────────
      appBarTitle: isLoading ? l10n.loadingBlunders : l10n.blunders,
      appBarActions: (ref, selected) => buildBlunderAppBarActions(
        ref: ref,

        selectedGameMove: selected,
        showFilterAction: true,
      ),

      // ── Master list ──────────────────────────────────────────────────────
      items: state.filteredItems,
      itemBuilder: (context, item, isSelected, onSelectDetail) =>
          _BlunderListItem(
            item: item,
            isSelected: isSelected,
            onTap: () => onSelectDetail(item),
          ),

      detailBuilder: (context, gameMove) =>
          BlunderDetailBody(gameMove: gameMove),

      // All items are directly navigable; TList == TDetail.
      detailsFlattener: (items) => items,

      // ── Load state ───────────────────────────────────────────────────────
      isLoading: isLoading && state.filteredItems.isEmpty,
      error: hasError ? (state.errorMessage ?? l10n.errorUnknown) : null,
      onRetry: () => ref.read(blunderReviewProvider.notifier).loadItems(),

      // ── Empty states ─────────────────────────────────────────────────────
      emptyMaster: const _EmptyView(),
      emptyDetail: const _EmptyDetail(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _BlunderListItem
// ─────────────────────────────────────────────────────────────────────────────

/// A single row in the blunder master list.
///
/// Displays:
/// - A leading icon indicating blunder (red) or missed opportunity (orange).
/// - The move label with evaluation delta and type badge.
/// - A trailing reviewed/unreviewed indicator icon.
/// - A selection highlight tint when [isSelected] is true (tablet only).
///
class _BlunderListItem extends ConsumerWidget {
  final GameMove item;

  /// Whether this item is the currently selected detail on tablet.
  final bool isSelected;
  final VoidCallback onTap;

  const _BlunderListItem({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final reviewed = ref.watch(isMoveReviewedProvider(item.key));
    final isBlunder = item.isOwnError;
    final isLostOpportunity = item.isMissedOpportunity;

    final hasLossData =
        (item.evalBefore != null && item.evalAfter != null) ||
        item.mateBefore != null ||
        item.mateAfter != null;

    return ListTile(
      tileColor: isSelected
          ? Theme.of(
              context,
            ).colorScheme.secondaryContainer.withValues(alpha: 0.4)
          : null,
      leading: Icon(
        isBlunder ? Icons.crisis_alert : Icons.lightbulb_outline,
        color: isBlunder
            ? Theme.of(context).colorScheme.error
            : context.appColors.lostOpportunity,
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              item.moveLabel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          BlunderTypeBadge(gameMove: item),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Evaluation loss line ────────────────────────────────────────
          if (hasLossData)
            Text(
              l10n.lossWithChain(
                item.lossLabel(l10n),
                item.evalChainLabel(includeBefore2: isLostOpportunity),
              ),
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.error,
              ),
            ),

          // ── Game metadata line ──────────────────────────────────────────
          // GamePlayersRow is the plain, non-interactive atom — safe to nest
          // inside this tappable ListTile, unlike the expandable GameInfoHeader.
          if (item.game != null)
            DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GamePlayersRow(game: item.game!),
                  Text('${item.game!.result} · ${item.game!.formattedDate}'),
                ],
              ),
            ),
        ],
      ),
      trailing: reviewed
          ? Icon(Icons.check_circle, color: context.appColors.success, size: 20)
          : Icon(
              Icons.radio_button_unchecked,
              color: Theme.of(context).colorScheme.outlineVariant,
              size: 20,
            ),
      onTap: onTap,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _EmptyDetail
// ─────────────────────────────────────────────────────────────────────────────

/// Tablet placeholder shown in the detail panel before any item is selected.
class _EmptyDetail extends StatelessWidget {
  const _EmptyDetail();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.manage_search,
            size: 56,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.selectBlunderToReview,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _EmptyView
// ─────────────────────────────────────────────────────────────────────────────

/// Shown inside the master list area when no items match the active filters.
class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_outline, size: 64, color: Colors.green[300]),
          const SizedBox(height: 16),
          Text(
            l10n.noBlundersWithFilters,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
