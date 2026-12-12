// presentation/shared/adaptive/adaptive_master_detail.dart

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/adaptive/resizable_vertical_divider.dart';
import 'adaptive_breakpoints.dart';
import 'adaptive_master_detail_action.dart';
import 'adaptive_app_bar.dart';

// ── Scroll threshold ──────────────────────────────────────────────────────────

/// Distance from the bottom of the list (in logical pixels) at which
/// [AdaptiveMasterDetail] fires [AdaptiveMasterDetail.onScrollNearEnd].
///
/// Triggering the next-page load slightly before the user actually reaches
/// the end of the list hides latency and provides a seamless scrolling
/// experience.
const double _kScrollNearEndThreshold = 300.0;

/// Minimum width (in logical pixels) for the master panel in tablet
/// layout, so a manual resize can never shrink it to nothing.
const double _kMinMasterWidth = 240.0;

/// Minimum width (in logical pixels) for the detail panel in tablet
/// layout, so a manual resize can never shrink it to nothing.
const double _kMinDetailWidth = 320.0;

// ── AdaptiveMasterDetail ──────────────────────────────────────────────────────

/// A self-contained, responsive master-detail widget that owns its own
/// [Scaffold], [AppBar], [ScrollController], and phone-navigation logic.
///
/// ## Generic parameters
///
/// - `TList`   — the type of each item in the master list (e.g. `Game`).
/// - `TDetail` — the type of the selected detail item shown in the detail
///   panel or pushed phone screen (e.g. `GameMove`).
///
/// When the master and detail use the same domain type (the common case,
/// e.g. `OpeningImprovementMove`), declare both type parameters the same:
/// `AdaptiveMasterDetail<OpeningImprovementMove, OpeningImprovementMove>`.
///
/// When a list item contains selectable sub-items of a different type
/// (e.g. a `Game` card that expands to reveal `GameMove` blunders), use
/// different type parameters and inject the [onSelectDetail] callback from
/// [itemBuilder] into the sub-item widgets.
///
/// ## Tablet layout (width ≥ [kTabletBreakpoint])
///
/// ```
/// ┌──────────────────────────────────────────────────────┐
/// │  AdaptiveMasterDetailAppBar (full width)             │
/// ├─────────────────────┬────────────────────────────────┤
/// │   master (flex 4)   │   detail panel (flex 6)        │
/// │   (scrollable list) │   (detailBuilder or empty)     │
/// └─────────────────────┴────────────────────────────────┘
/// ```
///
/// Tapping a list item updates the detail panel inline; no navigation occurs.
///
/// ## Phone layout (width < [kTabletBreakpoint])
///
/// Only the master list is visible.  When the user selects a detail item,
/// a [_DetailOnlyScreen] is pushed onto the navigator stack.  That screen
/// manages its own prev/next navigation through the flat-detail list without
/// popping and re-pushing.
///
/// ## AppBar
///
/// The shared [AdaptiveAppBar] is built from:
/// - [appBarTitle] — fixed title text, the same on every viewport.
/// - [appBarLeading] — optional custom leading widget (e.g. a go_router
///   back button); when null Flutter's default behavior applies.
/// - [appBarActions] — a callback invoked inside [build] that returns the
///   screen-specific action list.  It receives a [WidgetRef] so it can call
///   `ref.watch(...)` to produce reactive actions (e.g. an engine toggle
///   whose icon reflects the current engine state).
/// - Built-in prev/next navigation and position indicator, driven by
///   [detailsFlattener].
///
/// ## Infinite scroll
///
/// When [onScrollNearEnd] is provided, [AdaptiveMasterDetail] attaches a
/// [ScrollController] to the master [ListView] and fires the callback
/// whenever the user scrolls within [_kScrollNearEndThreshold] pixels of
/// the end.  [isLoadingMore] controls a spinner shown below the last item.
/// [loadMoreError] + [onRetryLoadMore] show a retry row on failure.
///
/// ## Loading / error states
///
/// [isLoading], [error], and [onRetry] describe the state of the initial
/// data load.  These are shown inside the master panel so the Scaffold and
/// AppBar remain stable regardless of load state.
class AdaptiveMasterDetail<TList, TDetail extends Object>
    extends ConsumerStatefulWidget {
  // ── AppBar ─────────────────────────────────────────────────────────────────

  /// Fixed title text rendered in [AdaptiveAppBar].
  final String appBarTitle;

  /// Optional custom leading widget for the outer [Scaffold]'s [AppBar].
  ///
  /// Pass an [IconButton] here when the screen uses go_router and needs a
  /// custom back action (e.g. `context.go('/')`).  Leave null to use
  /// Flutter's default leading behavior (auto back button on pushed routes,
  /// nothing on root routes).
  final Widget? appBarLeading;

  /// Builds the list of screen-specific actions shown in [AdaptiveAppBar].
  ///
  /// Called inside [build], so `ref.watch(...)` calls made within this
  /// callback register reactive dependencies on this widget.  The AppBar
  /// therefore rebuilds automatically when any watched provider changes
  /// (e.g. engine enabled/disabled).
  ///
  /// Receives:
  /// - [WidgetRef] `ref`  — use for `ref.watch` / `ref.read`.
  /// - `TDetail? selectedItem` — the currently selected detail item, or
  ///   null when nothing is selected.  Use this to enable/disable actions
  ///   that only apply when a detail is active.
  final List<AdaptiveMasterDetailAction> Function(
    WidgetRef ref,
    TDetail? selectedItem,
  )
  appBarActions;

  // ── Items ──────────────────────────────────────────────────────────────────

  /// The items to display in the master [ListView].
  final List<TList> items;

  /// Builds the widget for a single master-list item.
  ///
  /// Parameters:
  /// - [BuildContext] `context`.
  /// - `TList item`  — the list item to render.
  /// - `bool isSelected` — whether this item (or a sub-item it contains) is
  ///   the currently selected detail.  Use to apply a highlight tint.
  /// - `void Function(TDetail) onSelectDetail` — call this when the user
  ///   selects a detail item.  Pass the top-level item when `TList == TDetail`,
  ///   or a sub-item (e.g. a blunder row) when `TList != TDetail`.
  ///   [AdaptiveMasterDetail] handles the rest: updating selection state,
  ///   updating the detail panel on tablet, and pushing [_DetailOnlyScreen]
  ///   on phone.
  final Widget Function(
    BuildContext context,
    TList item,
    bool isSelected,
    void Function(TDetail detail) onSelectDetail,
  )
  itemBuilder;

  /// Builds the body of the detail panel / phone screen for a selected item.
  ///
  /// Must NOT contain its own [Scaffold]; [AdaptiveMasterDetail] provides
  /// the [Scaffold] in both tablet (inline panel) and phone (pushed screen)
  /// contexts.
  final Widget Function(BuildContext context, TDetail item) detailBuilder;

  // ── Navigation ─────────────────────────────────────────────────────────────

  /// Flattens [items] into the ordered list of [TDetail] items used for
  /// prev/next navigation and the position indicator.
  ///
  /// When `TList == TDetail` simply return `items` directly:
  /// ```dart
  /// detailsFlattener: (items) => items,
  /// ```
  ///
  /// When `TList != TDetail` (e.g. `TList = Game`, `TDetail = GameMove`),
  /// expand the nested structure:
  /// ```dart
  /// detailsFlattener: (games) =>
  ///     games.expand((g) => g.moves).toList(),
  /// ```
  ///
  /// When null, prev/next navigation and the position indicator are disabled.
  final List<TDetail> Function(List<TList> items)? detailsFlattener;

  /// Determines whether a given `TList` item should be highlighted as
  /// "selected" in the master list.
  ///
  /// When null, falls back to `item == selectedDetail` (identity/value
  /// equality), which is correct whenever `TList == TDetail`.
  ///
  /// For `TList != TDetail` (e.g. `TList = Game`), provide a custom
  /// predicate:
  /// ```dart
  /// isItemSelected: (game, selectedMove) =>
  ///     selectedMove != null && game.moves.contains(selectedMove),
  /// ```
  final bool Function(TList item, TDetail? selectedDetail)? isItemSelected;

  /// Optional callback notified whenever the selected detail item changes,
  /// whether by tapping in the master list or by navigating prev/next inside
  /// a pushed phone screen.
  final void Function(TDetail item)? onItemSelected;

  /// Optional initial selected detail item.
  ///
  /// If provided and the item exists in the current [items] list (after flattening),
  /// it will be automatically selected when the widget is first built or when
  /// this parameter changes from outside.
  final TDetail? initialDetail;
  // ── Initial load state ─────────────────────────────────────────────────────

  /// When `true` and [items] is empty, the master panel shows a
  /// [CircularProgressIndicator] instead of an empty list.
  final bool isLoading;

  /// When non-null, the master panel shows an error view with this message
  /// and an optional [onRetry] button.
  final String? error;

  /// Callback wired to the retry button shown when [error] is non-null.
  final VoidCallback? onRetry;

  // ── Infinite scroll ────────────────────────────────────────────────────────

  /// Called when the user scrolls within [_kScrollNearEndThreshold] pixels
  /// of the end of the master list.  Typically triggers a next-page load.
  final VoidCallback? onScrollNearEnd;

  /// When `true`, a [CircularProgressIndicator] is appended below the last
  /// list item to signal that more items are being fetched.
  final bool isLoadingMore;

  /// When non-null, a retry row is shown below the last list item instead
  /// of the loading spinner.  Used when a page-load request fails.
  final String? loadMoreError;

  /// Callback wired to the retry button shown when [loadMoreError] is
  /// non-null.
  final VoidCallback? onRetryLoadMore;

  // ── Layout ─────────────────────────────────────────────────────────────────

  /// Widget shown in the master panel when [items] is empty and the screen
  /// is neither loading nor in error.  Defaults to a generic placeholder.
  final Widget? emptyMaster;

  /// Widget shown in the tablet detail panel when no item has been selected.
  /// Defaults to [_DefaultEmptyDetail].
  final Widget? emptyDetail;

  /// Flex ratio for the master panel column on tablet. Defaults to `4`.
  final int masterFlex;

  /// Flex ratio for the detail panel column on tablet. Defaults to `6`.
  final int detailFlex;

  /// Minimum width for the master panel in tablet layout when resized
  /// manually. Default 240.0.
  final double minMasterWidth;

  /// Minimum width for the detail panel in tablet layout when resized
  /// manually. Default 320.0.
  final double minDetailWidth;

  const AdaptiveMasterDetail.list({
    super.key,
    required this.appBarTitle,
    this.appBarLeading,
    required this.appBarActions,
    required this.items,
    required this.itemBuilder,
    required this.detailBuilder,
    this.detailsFlattener,
    this.isItemSelected,
    this.onItemSelected,
    this.isLoading = false,
    this.error,
    this.onRetry,
    this.onScrollNearEnd,
    this.isLoadingMore = false,
    this.loadMoreError,
    this.onRetryLoadMore,
    this.emptyMaster,
    this.emptyDetail,
    this.masterFlex = 4,
    this.detailFlex = 6,
    this.minMasterWidth = _kMinMasterWidth,
    this.minDetailWidth = _kMinDetailWidth,
    this.initialDetail,
  });

  @override
  ConsumerState<AdaptiveMasterDetail<TList, TDetail>> createState() =>
      _AdaptiveMasterDetailState<TList, TDetail>();

  // ── detailOnly factory ─────────────────────────────────────────────────────

  /// Creates a standalone detail screen without a master list.
  ///
  /// Use this when you want to navigate directly to a detail view from outside
  /// a master-detail screen — for example, tapping a blunder inside a games
  /// list screen to open the blunder board directly, without showing the full
  /// blunder list.
  ///
  /// Internally this instantiates [_DetailOnlyScreen], the same widget that
  /// [AdaptiveMasterDetail.list] pushes on phone when the user selects an item.
  /// The [detailBuilder] therefore receives the same environment it would in
  /// the list flow — a [Scaffold] with [AdaptiveAppBar] is already
  /// provided.
  ///
  /// ## Navigation between siblings
  ///
  /// Pass [siblings] to enable ◀▶ navigation between related items (e.g. all
  /// blunders of the same game).  When [siblings] is empty (the default) the
  /// AppBar shows no navigation arrows.
  ///
  /// ## AppBar actions
  ///
  /// Pass the same [appBarActions] callback used by the corresponding
  /// [AdaptiveMasterDetail.list] screen, but omit list-only actions such as
  /// filter controls (use the `showFilterAction` parameter of the shared
  /// actions builder if one exists for this domain).
  ///
  /// ## Parameters
  ///
  /// - [appBarTitle]    — title shown in [AdaptiveAppBar].
  /// - [appBarLeading]  — optional custom leading widget (e.g. a back button).
  ///   When null Flutter's navigator provides a back button automatically.
  /// - [appBarActions]  — reactive actions callback; receives [WidgetRef] and
  ///   the currently displayed [TDetail] item (never null in this mode).
  /// - [detailBuilder]  — builds the detail body widget for a given item.
  /// - [initialDetail]  — the item to display when the screen opens.
  /// - [siblings]       — ordered list of all navigable items; [initialDetail]
  ///   must be an element of this list for the position indicator to work.
  ///   Leave empty to disable ◀▶ navigation.
  static Widget detailOnly<TList, TDetail extends Object>({
    required String appBarTitle,
    Widget? appBarLeading,
    required List<AdaptiveMasterDetailAction> Function(
      WidgetRef ref,
      TDetail? selectedItem,
    )
    appBarActions,
    required Widget Function(BuildContext context, TDetail item) detailBuilder,
    required TDetail initialDetail,
    List<TDetail> siblings = const [],
  }) {
    final int initialIndex = siblings.isEmpty
        ? 0
        : siblings.indexOf(initialDetail);
    return _DetailOnlyScreen<TDetail>(
      appBarTitle: appBarTitle,
      appBarLeading: appBarLeading,
      allDetails: List<TDetail>.unmodifiable(siblings),
      initialIndex: initialIndex < 0 ? 0 : initialIndex,
      initialDetail: initialDetail,
      appBarActions: appBarActions,
      detailBuilder: detailBuilder,
      // No master list to sync — callback is a no-op.
      onDetailChanged: (_) {},
    );
  }
}

// ── State ─────────────────────────────────────────────────────────────────────

class _AdaptiveMasterDetailState<TList, TDetail extends Object>
    extends ConsumerState<AdaptiveMasterDetail<TList, TDetail>> {
  /// The currently selected detail item.  Null means no item has been
  /// selected yet; the tablet detail panel shows [emptyDetail] and
  /// navigation buttons are disabled.
  TDetail? _selectedDetail;

  /// Flat list of all navigable [TDetail] items, derived from [items] via
  /// [detailsFlattener].  Empty when [detailsFlattener] is null (navigation
  /// disabled).
  List<TDetail> _flatDetails = [];

  TDetail? _lastProcessedInitialDetail;

  late final ScrollController _scrollController;

  /// Width requested by the user via drag in tablet layout. Null means "no
  /// manual resize yet, use the default derived from [masterFlex]/
  /// [detailFlex]". Volatile: resets when this screen is disposed, by design
  /// (same convention as the board's resize state).
  double? _desiredMasterWidth;

  void _onDividerDrag(double dx, double defaultWidth) {
    final base = _desiredMasterWidth ?? defaultWidth;
    setState(() => _desiredMasterWidth = base + dx);
  }

  // ── Lifecycle ───────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
    _rebuildFlatDetails();
    // Apply initialDetail after  the widget is mounted
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyInitialDetail();
    });
  }

  @override
  void didUpdateWidget(AdaptiveMasterDetail<TList, TDetail> old) {
    super.didUpdateWidget(old);
    // Rebuild the flat-detail list whenever the items list changes so that
    // navigation indices and the position indicator stay accurate.
    if (old.items != widget.items) {
      _rebuildFlatDetails();

      // If the previously selected item is no longer present in the new
      // flat list (e.g. after filtering), clear the selection so the detail
      // panel does not show stale content.
      if (_selectedDetail != null && !_flatDetails.contains(_selectedDetail)) {
        setState(() => _selectedDetail = null);
      }
    }
    // Handle external initialDetail changes
    if (old.initialDetail != widget.initialDetail) {
      final newInitial = widget.initialDetail;
      if (newInitial != null && _flatDetails.contains(newInitial)) {
        // Only update if different from current selection
        if (_selectedDetail != newInitial) {
          setState(() => _selectedDetail = newInitial);
          widget.onItemSelected?.call(newInitial);
        }
        _lastProcessedInitialDetail = newInitial;
      } else if (newInitial == null && _lastProcessedInitialDetail != null) {
        // If initialDetail is cleared and it matched the current selection, clear
        if (_lastProcessedInitialDetail == _selectedDetail) {
          setState(() => _selectedDetail = null);
        }
        _lastProcessedInitialDetail = null;
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  /// Recomputes [_flatDetails] from the current [items] using
  /// [detailsFlattener].  Clears the list when flattener is null.
  void _rebuildFlatDetails() {
    _flatDetails = widget.detailsFlattener?.call(widget.items) ?? [];
  }

  void _applyInitialDetail() {
    final initial = widget.initialDetail;
    if (initial != null && _flatDetails.contains(initial)) {
      setState(() {
        _selectedDetail = initial;
        _lastProcessedInitialDetail = initial;
      });
      widget.onItemSelected?.call(initial);
    }
  }

  /// Fires [onScrollNearEnd] when the scroll position approaches the end
  /// of the master list.
  void _onScroll() {
    if (widget.onScrollNearEnd == null) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - _kScrollNearEndThreshold) {
      widget.onScrollNearEnd!();
    }
  }

  /// 0-based index of [_selectedDetail] in [_flatDetails].
  /// Returns null when nothing is selected or navigation is disabled.
  int? get _selectedIndex {
    if (_selectedDetail == null || _flatDetails.isEmpty) return null;
    final idx = _flatDetails.indexOf(_selectedDetail as TDetail);
    return idx >= 0 ? idx : null;
  }

  // ── Selection ────────────────────────────────────────────────────────────

  /// Handles detail selection from either the master list (tap) or
  /// the phone screen's navigation arrows.
  ///
  /// On tablet: updates [_selectedDetail] and repaints the detail panel.
  /// On phone:  additionally pushes [_DetailOnlyScreen] onto the navigator.
  void _onSelectDetail(BuildContext context, TDetail detail) {
    setState(() => _selectedDetail = detail);
    widget.onItemSelected?.call(detail);
    if (!isTablet(context)) {
      _pushPhoneDetail(context, detail);
    }
  }

  /// Pushes a [_DetailOnlyScreen] for [detail].
  ///
  /// The phone screen manages its own internal prev/next navigation and
  /// notifies us via [_onPhoneDetailChanged] so [_selectedDetail] stays
  /// in sync (keeps the list highlight correct when the user pops back).
  void _pushPhoneDetail(BuildContext context, TDetail detail) {
    // Determine the starting index within the flat-detail list.  When
    // detailsFlattener is null the index is meaningless, so we pass -1.
    final int initialIndex = _flatDetails.isEmpty
        ? -1
        : _flatDetails.indexOf(detail);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _DetailOnlyScreen<TDetail>(
          appBarTitle: widget.appBarTitle,
          // No custom leading: the navigator supplies a back button
          // automatically for pushed routes in the list flow.
          appBarLeading: null,
          allDetails: List<TDetail>.unmodifiable(_flatDetails),
          initialIndex: initialIndex < 0 ? 0 : initialIndex,
          appBarActions: widget.appBarActions,
          detailBuilder: widget.detailBuilder,
          onDetailChanged: _onPhoneDetailChanged,
          // Pass the initial detail directly for the case where
          // detailsFlattener is null (no flat list available).
          initialDetail: detail,
        ),
      ),
    );
  }

  /// Called by [_DetailOnlyScreen] whenever the user navigates to a
  /// different item via the built-in prev/next buttons.  Keeps
  /// [_selectedDetail] in sync so the list highlight is correct when the
  /// user pops back to the master list.
  void _onPhoneDetailChanged(TDetail detail) {
    if (mounted) setState(() => _selectedDetail = detail);
    widget.onItemSelected?.call(detail);
  }

  // ── AppBar builder ────────────────────────────────────────────────────────

  /// Builds the [AdaptiveAppBar] for the outer [Scaffold].
  ///
  /// Called inside [build] so that any `ref.watch(...)` calls made within
  /// [appBarActions] register reactive dependencies on this widget.
  AdaptiveAppBar _buildAppBar() {
    final int? idx = _selectedIndex;
    return AdaptiveAppBar(
      title: widget.appBarTitle,
      leading: widget.appBarLeading,
      actions: widget.appBarActions(ref, _selectedDetail),
      onPreviousItem: (idx != null && idx > 0)
          ? () => _onSelectDetail(context, _flatDetails[idx - 1])
          : null,
      onNextItem: (idx != null && idx < _flatDetails.length - 1)
          ? () => _onSelectDetail(context, _flatDetails[idx + 1])
          : null,
      currentItemIndex: idx,
      totalItems: _flatDetails.isEmpty ? null : _flatDetails.length,
    );
  }

  // ── Master panel content ──────────────────────────────────────────────────

  /// Builds the content of the master panel.
  ///
  /// Shows a loading spinner, error view, empty placeholder, or the
  /// scrollable [ListView] depending on current state.
  Widget _buildMasterContent(BuildContext context) {
    // Initial loading state (no items yet).
    if (widget.isLoading && widget.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    // Error state.
    if (widget.error != null) {
      return _ErrorView(message: widget.error!, onRetry: widget.onRetry);
    }

    // Empty state (items loaded but list is empty).
    if (widget.items.isEmpty) {
      return widget.emptyMaster ?? const _DefaultEmptyMaster();
    }

    // Normal list.
    return ListView.builder(
      controller: _scrollController,
      // Extra slots for the loading spinner / error row at the bottom.
      itemCount:
          widget.items.length +
          (widget.isLoadingMore ? 1 : 0) +
          (widget.loadMoreError != null ? 1 : 0),
      itemBuilder: (context, index) {
        // ── Load-more footer ─────────────────────────────────────────────
        if (index == widget.items.length) {
          if (widget.isLoadingMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          if (widget.loadMoreError != null) {
            return _LoadMoreErrorRow(
              message: widget.loadMoreError!,
              onRetry: widget.onRetryLoadMore,
            );
          }
        }

        if (index >= widget.items.length) return const SizedBox.shrink();

        final TList item = widget.items[index];

        // Determine whether this list item should be highlighted.
        final bool selected = widget.isItemSelected != null
            ? widget.isItemSelected!(item, _selectedDetail)
            : (item == _selectedDetail);

        return widget.itemBuilder(
          context,
          item,
          selected,
          (detail) => _onSelectDetail(context, detail),
        );
      },
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(),
      body: isTablet(context)
          ? _buildTabletLayout(context)
          : _buildMasterContent(context),
    );
  }

  /// Side-by-side tablet layout: master (left) + detail (right), split by a
  /// draggable divider. Master width defaults to the [masterFlex]/
  /// [detailFlex] ratio and can be resized manually; the resolved width is
  /// clamped between [minMasterWidth] and (totalWidth - [minDetailWidth]).
  Widget _buildTabletLayout(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final defaultWidth =
            totalWidth *
            widget.masterFlex /
            (widget.masterFlex + widget.detailFlex);
        final upperBound = math.max(
          widget.minMasterWidth,
          totalWidth - widget.minDetailWidth,
        );
        final masterWidth = (_desiredMasterWidth ?? defaultWidth).clamp(
          widget.minMasterWidth,
          upperBound,
        );

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Master panel ─────────────────────────────────────────────
            SizedBox(width: masterWidth, child: _buildMasterContent(context)),

            ResizableVerticalDivider(
              onDrag: (dx) => _onDividerDrag(dx, defaultWidth),
            ),

            // ── Detail panel ────────────────────────────────────────────────
            Expanded(
              child: _selectedDetail != null
                  ? KeyedSubtree(
                      key: ValueKey(_selectedDetail),
                      child: widget.detailBuilder(context, _selectedDetail!),
                    )
                  : (widget.emptyDetail ?? const _DefaultEmptyDetail()),
            ),
          ],
        );
      },
    );
  }
}
// ── Phone detail screen ───────────────────────────────────────────────────────

/// A full-screen route pushed onto the navigator when the user selects a
/// detail item on a phone viewport.
///
/// Unlike a static push-and-pop model, [_DetailOnlyScreen] manages its own
/// navigation through the flat-detail list internally.  When the user taps
/// ◀ or ▶, the screen updates in place (no pop + re-push animation).
/// The [onDetailChanged] callback keeps the parent
/// [_AdaptiveMasterDetailState] in sync so the master list highlight is
/// correct when the user eventually pops back.
///
/// [_DetailOnlyScreen] is a [ConsumerStatefulWidget] so that [appBarActions]
/// can call `ref.watch(...)` and the screen reacts to provider changes
/// (e.g. the engine toggle icon updating when the engine is switched on/off).
class _DetailOnlyScreen<TDetail extends Object> extends ConsumerStatefulWidget {
  /// Fixed title forwarded to [AdaptiveAppBar].
  final String appBarTitle;

  /// Optional custom leading widget for the [AdaptiveAppBar].
  ///
  /// When null, Flutter's navigator supplies a back button automatically for
  /// pushed routes (phone list flow).  In standalone [detailOnly] mode a
  /// custom widget such as a go_router [BackButton] should be provided.
  final Widget? appBarLeading;

  /// The complete ordered flat-detail list.  Used for prev/next navigation.
  /// Empty when [detailsFlattener] was not provided to [AdaptiveMasterDetail].
  final List<TDetail> allDetails;

  /// 0-based starting index within [allDetails].
  final int initialIndex;

  /// The starting detail item.  Used directly when [allDetails] is empty
  /// (navigation disabled).
  final TDetail initialDetail;

  /// Same callback provided to [AdaptiveMasterDetail].  Called in [build]
  /// with this screen's [WidgetRef] so reactive actions work correctly.
  final List<AdaptiveMasterDetailAction> Function(
    WidgetRef ref,
    TDetail? selectedItem,
  )
  appBarActions;

  /// Builds the detail body for a given item.
  final Widget Function(BuildContext context, TDetail item) detailBuilder;

  /// Notifies the parent state whenever this screen navigates to a
  /// different detail item.
  final void Function(TDetail detail) onDetailChanged;

  const _DetailOnlyScreen({
    required this.appBarTitle,
    this.appBarLeading,
    required this.allDetails,
    required this.initialIndex,
    required this.initialDetail,
    required this.appBarActions,
    required this.detailBuilder,
    required this.onDetailChanged,
  });

  @override
  ConsumerState<_DetailOnlyScreen<TDetail>> createState() =>
      _DetailOnlyScreenState<TDetail>();
}

class _DetailOnlyScreenState<TDetail extends Object>
    extends ConsumerState<_DetailOnlyScreen<TDetail>> {
  late int _currentIndex;

  /// The detail item currently displayed by this screen.
  ///
  /// When [allDetails] is empty (navigation disabled), falls back to
  /// [initialDetail] and [_currentIndex] is ignored.
  TDetail get _currentDetail => widget.allDetails.isEmpty
      ? widget.initialDetail
      : widget.allDetails[_currentIndex];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  // ── Navigation ────────────────────────────────────────────────────────────

  void _gotoPrevious() {
    if (_currentIndex <= 0) return;
    setState(() => _currentIndex--);
    widget.onDetailChanged(_currentDetail);
  }

  void _gotoNext() {
    if (_currentIndex >= widget.allDetails.length - 1) return;
    setState(() => _currentIndex++);
    widget.onDetailChanged(_currentDetail);
  }

  // ── AppBar ────────────────────────────────────────────────────────────────

  /// Builds the AppBar for this pushed screen.
  ///
  /// Called inside [build] so `ref.watch(...)` calls within [appBarActions]
  /// register reactive dependencies on this widget.
  AdaptiveAppBar _buildAppBar() {
    final bool hasNav = widget.allDetails.isNotEmpty;
    return AdaptiveAppBar(
      title: widget.appBarTitle,
      // In the phone list flow appBarLeading is null and Flutter's navigator
      // supplies a back button automatically.  In standalone (detailOnly) mode
      // a custom leading widget (e.g. a go_router back button) may be provided.
      leading: widget.appBarLeading,
      actions: widget.appBarActions(ref, _currentDetail),
      onPreviousItem: (hasNav && _currentIndex > 0) ? _gotoPrevious : null,
      onNextItem: (hasNav && _currentIndex < widget.allDetails.length - 1)
          ? _gotoNext
          : null,
      currentItemIndex: hasNav ? _currentIndex : null,
      totalItems: hasNav ? widget.allDetails.length : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(),
      // ValueKey forces a full widget rebuild when the selected detail
      // changes.  This is important for detail bodies that initialize
      // provider state from the item passed to them (e.g.
      // OpeningPositionDetailBody uses a family provider keyed on `move`).
      body: KeyedSubtree(
        key: ValueKey(widget.allDetails.isEmpty ? 0 : _currentIndex),
        child: widget.detailBuilder(context, _currentDetail),
      ),
    );
  }
}

// ── Placeholder widgets ───────────────────────────────────────────────────────

/// Default content for the master panel when [items] is empty and the
/// screen is neither loading nor in error.
///
/// Callers can replace this with a domain-specific illustration via
/// [AdaptiveMasterDetail.emptyMaster].
class _DefaultEmptyMaster extends StatelessWidget {
  const _DefaultEmptyMaster();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.noItems,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Default content for the tablet detail panel when no item has been
/// selected yet.
///
/// Callers can replace this with a domain-specific illustration via
/// [AdaptiveMasterDetail.emptyDetail].
class _DefaultEmptyDetail extends StatelessWidget {
  const _DefaultEmptyDetail();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.touch_app_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.selectItemForDetail,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Error view shown in the master panel when [AdaptiveMasterDetail.error]
/// is non-null.
class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _ErrorView({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.red),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.refresh),
              label: Text(l10n.actionRetry),
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

/// Row appended at the bottom of the master [ListView] when a page load
/// fails.  Shows the error message and a retry button.
class _LoadMoreErrorRow extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _LoadMoreErrorRow({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: Text(message)),
          if (onRetry != null) ...[
            const SizedBox(width: 12),
            TextButton.icon(
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(l10n.actionRetry),
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}
