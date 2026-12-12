// presentation/shared/adaptive/adaptive_master_detail_action.dart

import 'package:material_ui/material_ui.dart';

/// Describes a single user action that appears in two places simultaneously:
///
/// 1. As an **inline icon button** in the [AdaptiveMasterDetailAppBar] — only
///    as many actions fit as the available width allows (computed at runtime
///    via [LayoutBuilder]).
/// 2. As a **labelled list tile** inside the always-visible overflow
///    [PopupMenuButton] — every action appears here regardless of whether it
///    is also shown inline, so no action is ever unreachable.
///
/// The [onTap] callback receives the [BuildContext] at the point where the
/// button or menu item is rendered.  This allows the callback to use
/// context-dependent APIs such as [ScaffoldMessenger] or
/// [showModalBottomSheet] without having to capture a potentially stale
/// context from an outer scope.
///
/// A null [onTap] disables the action: the icon button is rendered with no
/// press handler (greyed out by Material) and the overflow list tile is
/// shown with [PopupMenuItem.enabled] set to `false`.
@immutable
class AdaptiveMasterDetailAction {
  /// Icon rendered in the AppBar icon button and in the overflow menu tile.
  final IconData icon;

  /// Short descriptive text shown in the overflow menu tile and used as
  /// the icon button [Tooltip].
  ///
  /// Keep this concise (one or two words) so it fits comfortably inside the
  /// [PopupMenuButton] without wrapping.
  final String label;

  /// Callback invoked when the user taps either the inline icon button or
  /// the corresponding overflow menu item.
  ///
  /// Receives the [BuildContext] of the widget that rendered the button,
  /// which is guaranteed to have a [ScaffoldMessenger] and [Navigator]
  /// ancestor.  A null value disables the action entirely.
  final void Function(BuildContext context)? onTap;

  const AdaptiveMasterDetailAction({
    required this.icon,
    required this.label,
    this.onTap,
  });
}
