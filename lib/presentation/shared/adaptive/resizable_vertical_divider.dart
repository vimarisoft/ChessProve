// presentation/shared/adaptive/resizable_vertical_divider.dart

import 'package:material_ui/material_ui.dart';

/// Thin vertical divider with a wider invisible drag area, used to resize
/// the two columns of a side-by-side layout (e.g. master/detail panels).
///
/// A small grip icon is centered on the divider to hint that it is
/// draggable, mirroring the corner grip used by [ResizableBoardArea].
///
/// Purely presentational: drag deltas are reported via [onDrag] so the
/// caller owns the resulting width and can clamp it against its own bounds.
class ResizableVerticalDivider extends StatelessWidget {
  /// Called with the horizontal drag delta while the user drags the divider.
  final ValueChanged<double> onDrag;

  /// Width of the invisible hit area centered on the divider line.
  final double hitAreaWidth;

  const ResizableVerticalDivider({
    super.key,
    required this.onDrag,
    this.hitAreaWidth = 12.0,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanUpdate: (details) => onDrag(details.delta.dx),
        child: SizedBox(
          width: hitAreaWidth,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(width: 1, color: Theme.of(context).dividerColor),
              Icon(
                Icons.drag_indicator,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
