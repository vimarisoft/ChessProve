// presentation/opening_improvement/opening_improvement_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/domain/entities/opening_improvement_move.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_notifier.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_state.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_position_detail_body.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_master_detail.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_master_detail_action.dart';
import 'package:chess_prove/presentation/shared/board/shared_board_actions.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';

import 'package:chess_prove/presentation/shared/widgets/filters/eco_filter_section.dart';
import 'package:chess_prove/presentation/shared/widgets/filters/filter_sheet_section.dart';
import 'package:chess_prove/presentation/shared/widgets/filters/generic_filter_sheet.dart';
import 'package:chess_prove/presentation/shared/widgets/improvement_list_item.dart';

// ── Screen ────────────────────────────────────────────────────────────────────

/// The main screen for the Opening Improvement feature.
///
/// Displays a paginated, filterable list of [OpeningImprovementMove] items —
/// positions where the user's historical games deviated from the statistically
/// strongest continuation in the Lichess opening explorer.
///
/// ## Adaptive layout
///
/// The screen delegates entirely to [AdaptiveMasterDetail], which provides:
///
/// - **Phone portrait** — only the improvement list is shown.  Tapping an
///   item pushes a detail screen onto the navigator stack.
/// - **Tablet / phone landscape** — the list and the detail panel are shown
///   side by side.  Tapping an item updates the detail panel inline without
///   any navigation.
///
/// [AdaptiveMasterDetail] owns the [Scaffold], the shared [AppBar], the
/// [ScrollController] for infinite scroll, and all phone-navigation logic.
/// [OpeningImprovementScreen] is therefore a thin [ConsumerWidget] whose
/// only responsibilities are:
///
/// 1. Watching [openingImprovementProvider] and forwarding its state.
/// 2. Providing the [itemBuilder] and [detailBuilder] callbacks.
/// 3. Building the [AppBar] actions list (filter, engine toggle, Lichess).
/// 4. Opening the filter bottom sheet when the filter action is tapped.
///
/// ## AppBar
///
/// The shared [AdaptiveMasterDetailAppBar] is always titled "Openings" and
/// contains up to three screen-specific actions (more on narrow viewPorts are
/// moved to the overflow menu automatically):
///
/// - **Filters** — opens the filter + sort bottom sheet.  The label includes
///   the active-filter count so the user can see at a glance that the list is
///   filtered even when the sheet is closed.
/// - **Motor** — toggles Stockfish analysis via [engineEnabledProvider].
///   Disabled when no detail position is selected.
/// - **Lichess** — opens the current position in the Lichess Analysis Board
///   in an external browser.  Disabled when no detail position is selected.
///
/// The AppBar also provides built-in prev / next navigation (◀ ▶) and a
/// position indicator (e.g. "23/224") that step through the improvement list
/// in both the inline tablet panel and the pushed phone detail screen.
///
/// ## Infinite scroll
///
/// [AdaptiveMasterDetail] calls [onScrollNearEnd] when the user approaches
/// the end of the list, which triggers [OpeningImprovementNotifier.loadNextPage].
///
/// ## Filter sheet
///
/// [_openFilters] opens a modal bottom sheet with a draft copy of the
/// current [OpeningFilterSettings].  Changes are not applied until the user
/// taps "Apply", which calls [OpeningImprovementNotifier.applyFilters].
/// Dismissing the sheet discards all changes.
class OpeningImprovementScreen extends ConsumerWidget {
  const OpeningImprovementScreen({super.key});

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(openingImprovementProvider);
    final activeFilters = state.filters.activeFilterCount;
    final l10n = AppLocalizations.of(context);

    // ── Filter sheet ─────────────────────────────────────────────────────────
    //
    // Defined as a local function so it can capture [state] and [ref] from
    // the current build frame.  [ctx] is the [BuildContext] of the tapped
    // AppBar button, which is guaranteed to have Navigator and
    // ScaffoldMessenger ancestors and is therefore safe to use with
    // [showModalBottomSheet].
    Future<void> openFilters(BuildContext ctx) async {
      await showModalBottomSheet<void>(
        context: ctx,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) {
          OpeningFilterSettings draft = state.filters;
          return StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              final sections = [
                _buildSortSection(draft.sort, (sort) {
                  setSheetState(() => draft = draft.copyWith(sort: sort));
                }, l10n),
                _buildSpeedSection(draft.speed, (speed) {
                  setSheetState(() => draft = draft.copyWith(speed: speed));
                }, l10n),
                _buildColorSection(draft.userColor, (color) {
                  setSheetState(() => draft = draft.copyWith(userColor: color));
                }, l10n),
                _buildMinOccurrencesSection(draft.minOccurrences, (min) {
                  setSheetState(
                    () => draft = draft.copyWith(minOccurrences: min),
                  );
                }, l10n),
                EcoFilterSection(
                  currentSuperGroup: draft.ecoSuperGroup,
                  currentGroup: draft.ecoGroup,
                  onChanged: (superGroup, group) {
                    setSheetState(
                      () => draft = draft.copyWith(
                        ecoSuperGroup: superGroup,
                        ecoGroup: group,
                      ),
                    );
                  },
                ),
              ];

              return GenericFilterSheet(
                sections: sections,
                onApply: () {
                  Navigator.of(sheetContext).pop();
                  ref
                      .read(openingImprovementProvider.notifier)
                      .applyFilters(openingFilterSettings: draft);
                },
              );
            },
          );
        },
      );
    }

    // ── AppBar actions builder ────────────────────────────────────────────────
    //
    // This callback is invoked inside [AdaptiveMasterDetail.build] and inside
    // [_PhoneDetailScreen.build].  Any [ref.watch] calls made here register
    // reactive dependencies on the widget that invoked the callback, so both
    // the master screen and the pushed phone detail screen correctly rebuild
    // when [engineEnabledProvider] changes.
    List<AdaptiveMasterDetailAction> buildActions(
      WidgetRef actionRef,
      OpeningImprovementMove? selectedMove,
    ) => [
      AdaptiveMasterDetailAction(
        icon: activeFilters > 0 ? Icons.filter_alt : Icons.filter_alt_outlined,
        label: activeFilters > 0
            ? l10n.filtersWithCount(activeFilters)
            : l10n.filters,
        onTap: (ctx) => openFilters(ctx),
      ),
      ...buildOpeningImprovementAppBarActions(
        ref: actionRef,
        move: selectedMove,
        l10n: l10n,
      ),
    ];

    // ── AdaptiveMasterDetail ─────────────────────────────────────────────────
    return AdaptiveMasterDetail<
      OpeningImprovementMove,
      OpeningImprovementMove
    >.list(
      // ── AppBar ─────────────────────────────────────────────────────────────
      appBarTitle: l10n.openings,

      appBarActions: buildActions,

      // ── Items ──────────────────────────────────────────────────────────────
      items: state.items,

      // ── Item builder ───────────────────────────────────────────────────────
      //
      // [onSelectDetail] is injected by [AdaptiveMasterDetail] and handles the
      // full selection lifecycle: updating the tablet detail panel or pushing
      // the phone detail screen.
      itemBuilder: (context, item, isSelected, onSelectDetail) =>
          ImprovementListItem(
            item: item,
            isSelected: isSelected,
            onTap: () => onSelectDetail(item),
          ),

      // ── Detail builder ─────────────────────────────────────────────────────
      //
      // [OpeningPositionDetailBody] contains no Scaffold; it is safe to embed
      // inside both the tablet inline panel and the pushed phone screen.
      detailBuilder: (_, move) => OpeningPositionDetailBody(move: move),

      // ── Navigation ─────────────────────────────────────────────────────────
      //
      // Since TList == TDetail, the flat-detail list is simply [items] itself.
      // This enables the built-in prev/next AppBar navigation and the
      // position indicator ("23/224") in [AdaptiveMasterDetailAppBar].
      detailsFlattener: (items) => items,

      // ── Loading / error states ─────────────────────────────────────────────
      isLoading:
          state.status == OpeningImprovementStatus.initial ||
          state.status == OpeningImprovementStatus.loading,
      error: state.status == OpeningImprovementStatus.error
          ? (state.errorMessage ?? l10n.errorUnknown)
          : null,
      onRetry: () => ref.read(openingImprovementProvider.notifier).retry(),

      // ── Infinite scroll ────────────────────────────────────────────────────
      onScrollNearEnd: () =>
          ref.read(openingImprovementProvider.notifier).loadNextPage(),
      isLoadingMore: state.isLoadingMore,

      // ── Empty / detail placeholders ────────────────────────────────────────
      emptyMaster: const _EmptyView(),
      emptyDetail: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_graph,
              size: 64,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.selectPositionToAnalyze,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Filter section builders ───────────────────────────────────────────────────
//
// Pure rendering functions; no access to state or providers required.
// Kept as top-level private functions so they can be called from
// [OpeningImprovementScreen.build] without capturing any instance state.

/// Builds the "Sort" section of the filter sheet.
///
/// Provides two [ChoiceChip]s: sort by improvement margin (default) or by
/// occurrence count.
Widget _buildSortSection(
  OpeningImprovementSort currentSort,
  ValueChanged<OpeningImprovementSort> onChanged,
  AppLocalizations l10n,
) {
  return FilterSheetSection(
    label: l10n.sortBy,
    child: Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: Text(l10n.sortByImprovement),
          selected: currentSort == OpeningImprovementSort.byMargin,
          onSelected: (_) => onChanged(OpeningImprovementSort.byMargin),
        ),
        ChoiceChip(
          label: Text(l10n.sortByOccurrences),
          selected: currentSort == OpeningImprovementSort.byOccurrences,
          onSelected: (_) => onChanged(OpeningImprovementSort.byOccurrences),
        ),
      ],
    ),
  );
}

/// Builds the "Speed" section of the filter sheet.
///
/// An empty string key means "all speeds".
Widget _buildSpeedSection(
  String currentSpeed,
  ValueChanged<String> onChanged,
  AppLocalizations l10n,
) {
  final speeds = {
    '': l10n.filterAll,
    'bullet': 'Bullet',
    'blitz': 'Blitz',
    'rapid': 'Rapid',
    'classical': 'Classical',
  };
  return FilterSheetSection(
    label: l10n.speed,
    child: Wrap(
      spacing: 8,
      runSpacing: 6,
      children: speeds.entries
          .map(
            (e) => ChoiceChip(
              label: Text(e.value),
              selected: currentSpeed == e.key,
              onSelected: (_) => onChanged(e.key),
            ),
          )
          .toList(),
    ),
  );
}

/// Builds the "User color" section of the filter sheet.
///
/// An empty string key means "both colors".
Widget _buildColorSection(
  String currentColor,
  ValueChanged<String> onChanged,
  AppLocalizations l10n,
) {
  final colorOptions = {
    '': l10n.filterAll,
    'white': DisplayStrings.whiteSide(l10n),
    'black': DisplayStrings.blackSide(l10n),
  };
  return FilterSheetSection(
    label: l10n.userColor,
    child: Wrap(
      spacing: 8,
      children: colorOptions.entries
          .map(
            (e) => ChoiceChip(
              label: Text(e.value),
              selected: currentColor == e.key,
              onSelected: (_) => onChanged(e.key),
            ),
          )
          .toList(),
    ),
  );
}

/// Builds the "Minimum games" section of the filter sheet.
///
/// A [Slider] lets the user set a lower bound on how many times a position
/// must appear in their game history to be included in the list.  Filtering
/// out rarely-seen positions reduces noise in the improvement suggestions.
Widget _buildMinOccurrencesSection(
  int currentMin,
  ValueChanged<int> onChanged,
  AppLocalizations l10n,
) {
  const minOccurrencesMax = 20;
  return FilterSheetSection(
    label: l10n.minimumGames,
    child: Builder(
      builder: (context) => Row(
        children: [
          Expanded(
            child: Slider(
              value: currentMin.toDouble(),
              min: 1,
              max: minOccurrencesMax.toDouble(),
              divisions: minOccurrencesMax - 1,
              label: '$currentMin',
              onChanged: (value) => onChanged(value.round()),
            ),
          ),
          SizedBox(
            width: 50,
            child: Text(
              '$currentMin',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    ),
  );
}

// ── Empty view ────────────────────────────────────────────────────────────────

/// Shown when no items match the current filter settings.
///
/// The icon and message are intentionally generic so this view also serves
/// as a reasonable placeholder before the first load completes.
class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_graph,
            size: 64,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.noPositionsWithOpeningData,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
