// presentation/blunder_review/blunder_app_bar_actions.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/blunder_review/blunder_review_board_notifier.dart';
import 'package:chess_prove/presentation/providers/reviewed_moves_provider.dart';

import '../../../domain/entities/game_move.dart';
import '../../data/repositories/database_repository_provider.dart';
import '../shared/adaptive/adaptive_master_detail_action.dart';
import '../shared/board/shared_board_actions.dart';
import '../shared/board/simple_board_providers.dart';

import 'blunder_filter_sheet.dart';

// ─────────────────────────────────────────────────────────────────────────────
// buildBlunderAppBarActions
// ─────────────────────────────────────────────────────────────────────────────

/// Builds the list of [AdaptiveMasterDetailAction]s for any screen that shows
/// the blunder board detail — both [BlunderReviewScreen] (full list + detail)
/// and [BlunderSingleDetailScreen] (detail only, opened from a games list).
///
/// ## Reactive behavior
///
/// This function is called inside an [AdaptiveMasterDetail] build tree, so
/// every `ref.watch(...)` call registers a reactive dependency on the calling
/// widget.  The AppBar rebuilds automatically when:
/// - The global engine-enabled flag is toggled (via [buildSharedBoardActions]).
/// - [arrowVisibilityProvider] is toggled.
/// - [boardOrientationProvider] flips (via [buildSharedBoardActions]).
///
/// ## Action visibility
///
/// | Action         | [showFilterAction] | Enabled when                      |
/// |----------------|--------------------|-----------------------------------|
/// | Filters        | true only          | always (when visible)             |
/// | Reviewed       | —                  | detail active                     |
/// | View solution  | —                  | detail active + blunderMove known |
/// | Engine         | —                  | always                            |
/// | Flip board     | —                  | detail active                     |
/// | View on Lichess| —                  | detail active                     |
///
/// The last three rows (Engine, Flip board, View on Lichess) are produced by
/// the shared [buildSharedBoardActions] helper, which is also used by
/// `buildBlunderTrainerAppBarActions` in the blunder trainer screen — keeping
/// their icons, labels, and behavior identical across both screens.
///
/// ## Parameters
///
/// - [ref]              — [WidgetRef] from the calling build context.
/// - [context]          — [BuildContext] used for [SnackBar] and bottom sheets.
/// - [selectedGameMove]         — currently selected [GameMove], or null when no detail
///                        is active (tablet with no selection).
/// - [showFilterAction] — when `true` (default), includes the "Filters" action
///                        that opens [BlunderFilterSheet].  Pass `false` from
///                        [BlunderSingleDetailScreen], which has no filter list.
List<AdaptiveMasterDetailAction> buildBlunderAppBarActions({
  required WidgetRef ref,

  required GameMove? selectedGameMove,
  bool showFilterAction = true,
}) {
  debugPrint(
    "game move del selected en build appBar: ${selectedGameMove.hashCode}",
  );
  //watch the state of the detail to rebuild appBar when changes
  //select allows watch to  triggered only when real state changes, not async related changes
  final detailState = selectedGameMove == null
      ? null
      : ref.watch(
          blunderReviewBoardProvider(
            selectedGameMove,
          ).select((async) => async.value),
        );
  final reviewed =
      selectedGameMove != null &&
      ref.watch(isMoveReviewedProvider(selectedGameMove.key));
  final l10n = AppLocalizations.of(ref.context);

  // ── Action list ──────────────────────────────────────────────────────────
  return [
    // ── Statistics ──────────────────────────────────────────────────────
    // Only when a master list exists: the stats screen shares
    // `blunderReviewProvider.filter`, which only has meaning when the review
    // list is the caller. Pushes on top so the user can return with the
    // system back gesture or the AppBar back arrow.
    if (showFilterAction)
      AdaptiveMasterDetailAction(
        icon: Icons.bar_chart,
        label: l10n.statistics,
        onTap: (ctx) => ctx.push('/blunder-stats'),
      ),

    // ── Tendencies ────────────────────────────────────────────────────────
    // Latest errors vs the previous ones. It ignores the review filter, but
    // like the stats it only makes sense from the list screen, so it shares
    // [showFilterAction].
    if (showFilterAction)
      AdaptiveMasterDetailAction(
        icon: Icons.trending_up,
        label: l10n.trendsMenuLabel,
        onTap: (ctx) => ctx.push('/blunder-trends'),
      ),
    // ── Filters ────────────────────────────────────────────────────────────
    // Only included when [showFilterAction] is true, i.e. when a master list
    // exists.  [BlunderSingleDetailScreen] omits this action because there is
    // no filter state to modify.
    if (showFilterAction)
      AdaptiveMasterDetailAction(
        icon: Icons.filter_alt_outlined,
        label: l10n.filters,
        onTap: (ctx) => _openFilterSheet(ctx, ref),
      ),

    // ── Reviewed ──────────────────────────────────────────────────────────
    // Writes the reviewed flag to the repository. [isMoveReviewedProvider]
    // follows the database, so this icon and the list badge update on their own.
    AdaptiveMasterDetailAction(
      icon: reviewed ? Icons.task_alt : Icons.radio_button_unchecked,
      label: reviewed ? l10n.unmarkReviewed : l10n.markReviewed,
      onTap: selectedGameMove == null
          ? null
          : (ctx) async {
              final newReviewed = !reviewed;
              final repo = ref.read(databaseRepositoryProvider);
              final gm = selectedGameMove;
              await repo.setMoveReviewed(
                gm.gameId,
                gm.moveNumber,
                gm.halfMove,
                newReviewed,
              );

              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(
                      newReviewed ? l10n.markedReviewed : l10n.markedUnreviewed,
                    ),
                  ),
                );
              }
            },
    ),
    // ── View solution ────────────────────────────────────────────────────────
    // Unlocks the move navigator and toggles the solution arrows.
    // Only enabled when the board provider has computed the blunder move.
    ...buildShowBlunderArrowsAction(
      ref: ref,
      enabled: selectedGameMove != null && (detailState?.atProblem ?? false),
      l10n: l10n,
    ),

    // ── Engine / Flip board / View on Lichess ────────────────────────────
    // Shared across blunder review and blunder trainer screens — see
    // [buildSharedBoardActions] for icon/label/behavior details.
    ...buildSharedBoardActions(
      ref: ref,
      gameNavigationState: detailState,
      l10n: l10n,
    ),
  ];
}

// ── Private helpers ───────────────────────────────────────────────────────────

/// Opens [BlunderFilterSheet] as a modal bottom sheet.
void _openFilterSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => BlunderFilterSheet(),
  );
}
