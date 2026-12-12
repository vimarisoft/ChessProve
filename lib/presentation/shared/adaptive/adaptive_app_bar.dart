// presentation/shared/adaptive/adaptive_master_detail_app_bar.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'adaptive_master_detail_action.dart';

/// A shared [AppBar] used by every screen built on [AdaptiveMasterDetail] and more.
///
/// ## Built-in controls
///
/// In addition to the caller-supplied [actions], the AppBar always provides:
///
/// - **Position indicator** (`N/T`) — shown when [currentItemIndex] and
///   [totalItems] are non-null.  Displays the 1-based position of the
///   currently selected detail item within the full flat-detail list
///   (e.g. "23/224").  Hidden when there is no selection or when
///   [detailsFlattener] was not provided to [AdaptiveMasterDetail].
///
/// - **Prev / Next item buttons** (◀ ▶) — step through the flat-detail
///   list.  Shown only when at least one of [onPreviousItem] /
///   [onNextItem] is non-null.  Each button is automatically disabled
///   (null `onPressed`) when the selected item is already at the boundary
///   of the list.
///
/// - **Overflow menu** (⋮) — always present.  Lists every entry in
///   [actions] with its [AdaptiveMasterDetailAction.icon] and
///   [AdaptiveMasterDetailAction.label], regardless of whether it is also
///   shown as an inline icon.  This guarantees that every action is
///   reachable on any screen width.
///
/// ## Adaptive inline icons
///
/// [AdaptiveAppBar] uses a [LayoutBuilder] to measure the
/// width available at build time and computes how many [actions] can be
/// rendered as inline icon buttons before the overflow menu.  The
/// calculation subtracts the space consumed by fixed controls (leading
/// button, title, position indicator, navigation buttons, overflow button)
/// from the total width and divides the remainder by the standard icon
/// button width (48 dp).  Any actions that do not fit are present only
/// in the overflow menu.
///
/// ## Usage
///
/// [AdaptiveAppBar] is constructed internally by
/// [AdaptiveMasterDetail] and [_PhoneDetailScreen]; callers never
/// instantiate it directly.
class AdaptiveAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// Text shown as the [AppBar] title.  Typically the screen name,
  /// e.g. "Opening improvement".
  final String title;

  /// Optional custom leading widget.  When null the [AppBar] applies its
  /// default behavior: showing a back button when a route can be popped,
  /// or nothing otherwise.
  final Widget? leading;

  /// Screen-specific actions rendered as inline icons and in the overflow
  /// menu.  The order determines both the left-to-right inline order and
  /// the top-to-bottom overflow order.
  final List<AdaptiveMasterDetailAction> actions;

  /// Callback for the "previous item" button (◀).
  /// Null hides / disables the button.
  final VoidCallback? onPreviousItem;

  /// Callback for the "next item" button (▶).
  /// Null hides / disables the button.
  final VoidCallback? onNextItem;

  /// 0-based index of the selected detail item in the flat-detail list.
  /// Together with [totalItems] this drives the "N/T" position indicator.
  /// Null suppresses the indicator.
  final int? currentItemIndex;

  /// Total number of items in the flat-detail list.
  /// Used together with [currentItemIndex].
  final int? totalItems;

  const AdaptiveAppBar({
    super.key,
    required this.title,
    this.leading,
    required this.actions,
    this.onPreviousItem,
    this.onNextItem,
    this.currentItemIndex,
    this.totalItems,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  // ── Width-budget constants ─────────────────────────────────────────────────
  //
  // Each constant mirrors a known fixed-width element so the LayoutBuilder
  // calculation is stable across devices and font scales.

  /// Width of the leading button slot (back arrow or custom leading).
  static const double _kLeadingWidth = 56.0;

  /// Minimum safe width reserved for the title text.
  static const double _kMinTitleWidth = 120.0;

  /// Width of each inline action icon button.
  static const double _kActionIconWidth = 48.0;

  /// Width of the overflow (⋮) menu button.
  static const double _kOverflowWidth = 48.0;

  /// Width of the "N/T" position indicator including its horizontal padding.
  static const double _kPositionWidth = 68.0;

  /// Width of each navigation (◀ or ▶) button.
  static const double _kNavButtonWidth = 48.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final double availableWidth = constraints.maxWidth;

        final bool showNavigation =
            onPreviousItem != null || onNextItem != null;
        final bool showPosition =
            currentItemIndex != null && totalItems != null;

        // Compute how much width is consumed by fixed controls so we know
        // the remainder available for inline action icons.
        double reservedWidth =
            _kLeadingWidth + _kMinTitleWidth + _kOverflowWidth;
        if (showPosition) reservedWidth += _kPositionWidth;
        if (showNavigation) reservedWidth += _kNavButtonWidth * 2;

        final double remaining = (availableWidth - reservedWidth).clamp(
          0.0,
          double.infinity,
        );
        final int visibleCount = (remaining / _kActionIconWidth).floor().clamp(
          0,
          actions.length,
        );

        return AppBar(
          title: Text(title),
          leading: leading,
          // Honour the app-wide color scheme so this AppBar is visually
          // consistent with every other screen.
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          iconTheme: IconThemeData(
            color: Theme.of(context).colorScheme.onSurface,
          ),
          actions: [
            // ── Position indicator (N/T) ─────────────────────────────────
            if (showPosition)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  child: Text(
                    '${currentItemIndex! + 1}/$totalItems',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),

            // ── Previous / Next item navigation ──────────────────────────
            if (showNavigation) ...[
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: l10n.actionPrevious,
                onPressed: onPreviousItem,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: l10n.actionNext,
                onPressed: onNextItem,
              ),
            ],

            // ── Inline action icons (as many as fit) ─────────────────────
            for (final action in actions.take(visibleCount))
              IconButton(
                icon: Icon(action.icon),
                tooltip: action.label,
                onPressed: action.onTap != null
                    ? () => action.onTap!(context)
                    : null,
              ),

            // ── Overflow menu — always present, lists ALL actions ─────────
            //
            // Every action appears here with icon + label regardless of
            // whether it is also shown inline.  This guarantees no action
            // is ever hidden on narrow viewPorts.
            ...actions.isEmpty
                ? []
                : [
                    PopupMenuButton<int>(
                      icon: const Icon(Icons.more_vert),
                      tooltip: l10n.moreOptions,
                      onSelected: (index) =>
                          actions[index].onTap?.call(context),
                      itemBuilder: (_) => [
                        for (int i = 0; i < actions.length; i++)
                          PopupMenuItem<int>(
                            value: i,
                            enabled: actions[i].onTap != null,
                            child: ListTile(
                              leading: Icon(actions[i].icon),
                              title: Text(actions[i].label),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                      ],
                    ),
                  ],
          ],
        );
      },
    );
  }
}
