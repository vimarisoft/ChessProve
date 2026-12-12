// presentation/shared/adaptive/adaptive_breakpoints.dart

import 'package:material_ui/material_ui.dart';

/// Single source of truth for responsive layout thresholds.
///
/// All screens and widgets that need to distinguish between narrow (phone)
/// and wide (tablet / desktop) layouts should import this file instead of
/// defining their own magic number.
///
/// Usage:
/// ```dart
/// if (isTablet(context)) { ... }
/// ```
const double kTabletBreakpoint = 600;

/// Returns `true` when the current viewport width is at least
/// [kTabletBreakpoint] logical pixels, indicating a tablet-sized or wider
/// screen where a side-by-side master-detail layout is appropriate.
bool isTablet(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kTabletBreakpoint;
