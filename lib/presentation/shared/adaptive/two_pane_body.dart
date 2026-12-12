// presentation/shared/adaptive/two_pane_body.dart

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'adaptive_breakpoints.dart';

/// Builds one zone of a [TwoPaneBody].
///
/// [isWide] tells whether the two-pane layout is active. [size] is the space
/// available to the zone; its height is infinite when the zone lives inside
/// a vertical scroll (single-column layout and footer).
typedef TwoPaneSlotBuilder =
    Widget Function(BuildContext context, bool isWide, Size size);

/// Page body that adapts to the space it is given.
///
/// - **Wide** (width >= [kTabletBreakpoint] and wider than tall): [primary]
///   and [secondary] sit side by side, each with its own scroll, and
///   [footer] stays pinned below them so it is always visible.
/// - **Narrow**: a single scrollable column with [primary], [secondary] and
///   [footer] stacked in that order.
///
/// The decision uses the layout constraints rather than the screen size, so
/// it also works in split-screen or multi-window modes.
class TwoPaneBody extends StatelessWidget {
  final TwoPaneSlotBuilder primary;
  final TwoPaneSlotBuilder secondary;
  final TwoPaneSlotBuilder footer;

  /// Maximum width of the content in the wide layout.
  final double maxWidth;

  /// Outer padding of the content and of each pane.
  final EdgeInsets padding;

  /// Vertical gap between zones in the narrow layout.
  static const double _gap = 32;

  const TwoPaneBody({
    super.key,
    required this.primary,
    required this.secondary,
    required this.footer,
    this.maxWidth = 960,
    this.padding = const EdgeInsets.all(24),
  });

  static bool _isWide(BoxConstraints c) =>
      c.maxWidth >= kTabletBreakpoint && c.maxWidth > c.maxHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => _isWide(constraints)
          ? _buildWide(context, constraints)
          : _buildNarrow(context, constraints),
    );
  }

  Widget _buildNarrow(BuildContext context, BoxConstraints constraints) {
    final size = Size(
      constraints.maxWidth - padding.horizontal,
      double.infinity,
    );
    return SingleChildScrollView(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          primary(context, false, size),
          const SizedBox(height: _gap),
          secondary(context, false, size),
          const SizedBox(height: _gap),
          footer(context, false, size),
        ],
      ),
    );
  }

  Widget _buildWide(BuildContext context, BoxConstraints constraints) {
    final width = math.min(constraints.maxWidth, maxWidth);
    final contentWidth = width - padding.horizontal;

    return Center(
      child: SizedBox(
        width: width,
        child: Column(
          children: [
            // The inner LayoutBuilder yields the exact height left for the
            // panes once the footer has taken its share.
            Expanded(
              child: LayoutBuilder(
                builder: (context, paneConstraints) {
                  final paneSize = Size(
                    contentWidth / 2,
                    paneConstraints.maxHeight - padding.vertical,
                  );
                  Widget pane(TwoPaneSlotBuilder slot) => Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: padding,
                        child: slot(context, true, paneSize),
                      ),
                    ),
                  );
                  return Row(children: [pane(primary), pane(secondary)]);
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                padding.left,
                0,
                padding.right,
                padding.bottom,
              ),
              child: footer(context, true, Size(contentWidth, double.infinity)),
            ),
          ],
        ),
      ),
    );
  }
}
