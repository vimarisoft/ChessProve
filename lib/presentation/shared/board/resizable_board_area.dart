// presentation/shared/board/resizable_board_area.dart

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Width reserved for [ResizableBoardArea]'s trailing slot (eval bar) and
/// its resize grip. Public so anything that needs to budget for this same
/// width elsewhere (e.g. [AdaptiveChessBoardDetailLayout]'s size clamps)
/// imports this instead of redeclaring its own copy.
const double kEvalBarWidth = 7.0;

/// Extra width the grip's *hit-test* area steals from the board's rightmost
/// column, on top of [kEvalBarWidth]. The eval bar itself stays 7px wide —
/// this only widens where drags are detected, since 7px is too narrow a
/// touch target on its own. Accepted trade-off: a fingertip landing in this
/// strip grabs the grip instead of a board square.
const double kGripExtraHitWidth = 14.0;

/// Height of the grip's hit-test area. Taller than its 24px painted size,
/// for the same touch-target reason as [kGripExtraHitWidth].
const double _kGripHitHeight = 44.0;

/// Displays a square chess board with an optional widget pinned to its
/// right (e.g. an evaluation bar) and a draggable resize handle.
///
/// This widget is purely presentational: [side] is the already-resolved
/// (clamped) side length, and drag deltas are reported via [onDrag] so the
/// caller can update its own state and recompute the clamped side. Keeping
/// state ownership in the caller lets it also resize sibling widgets (e.g. a
/// column reserved for the board) using the same resolved value.
///
/// The resize handle is painted within [trailing]'s reserved width, but its
/// *hit-test* area is larger — see [kGripExtraHitWidth] and
/// [_kGripHitHeight] — extending a bit into the board's rightmost column
/// and further down/up, purely to make it easier to grab on touch devices.
/// If [trailing] is null the handle still reserves [trailingWidth], just
/// with nothing drawn behind it.
class ResizableBoardArea extends StatelessWidget {
  /// The chess board widget to display, laid out as a square.
  final Widget board;

  /// Resolved (already clamped) side length in logical pixels.
  final double side;

  /// Optional content pinned to the right of the board, matching its
  /// height (e.g. [EvalBar]). May render nothing itself (e.g. the eval bar
  /// hides when the engine is off) — the grip's strip stays regardless.
  final Widget? trailing;

  /// Width reserved for [trailing] and the resize grip.
  final double trailingWidth;

  /// Called with the horizontal drag delta while the user drags the handle.
  final ValueChanged<double> onDrag;

  const ResizableBoardArea({
    super.key,
    required this.board,
    required this.side,
    required this.onDrag,
    this.trailing,
    this.trailingWidth = kEvalBarWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      // The grip's hit-test area intentionally pokes into the board below,
      // and possibly above the row's own height on very short boards.
      clipBehavior: Clip.none,
      children: [
        Row(
          mainAxisSize: MainAxisSize
              .min, // fixed-size area: never expand past side + trailingWidth
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: side, height: side, child: board),
            SizedBox(width: trailingWidth, height: side, child: trailing),
          ],
        ),
        Positioned(
          right: 0,
          bottom: 0,
          width: trailingWidth + kGripExtraHitWidth,
          height: _kGripHitHeight,
          child: _ResizeHandle(onDrag: onDrag, visualWidth: trailingWidth),
        ),
      ],
    );
  }
}

/// Drag handle used to resize [ResizableBoardArea]. Reports horizontal drag
/// delta only, since the board is always square.
///
/// Fills whatever size its parent [Positioned] gives it (the enlarged
/// hit-test area) but only *paints* the grip lines within [visualWidth],
/// bottom-right aligned — so the touch target is bigger than what's drawn.
class _ResizeHandle extends StatelessWidget {
  final ValueChanged<double> onDrag;
  final double visualWidth;

  const _ResizeHandle({required this.onDrag, required this.visualWidth});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeUpLeftDownRight,
      child: GestureDetector(
        // Opaque, not translucent: this hit-test area overlaps the board on
        // purpose, and a drag starting there must be claimed by the grip,
        // not passed through to the board underneath.
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) => onDrag(details.delta.dx),
        child: Align(
          alignment: Alignment.bottomRight,
          child: SizedBox(
            width: visualWidth,
            height: 24,
            child: const CustomPaint(painter: _GripPainter()),
          ),
        ),
      ),
    );
  }
}

/// Paints three short diagonal lines as a resize grip.
class _GripPainter extends CustomPainter {
  const _GripPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Two strokes per line — a pale halo under a dark line — so the grip
    // stays visible regardless of what's painted behind it (e.g. the eval
    // bar's white or black portion).
    final halo = Paint()
      ..color = Colors.white70
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = Colors.black87
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    final unit = math.min(size.width, size.height) / 3;
    for (var i = 0; i < 3; i++) {
      final offset = i * unit;
      final start = Offset(size.width - offset, size.height);
      final end = Offset(size.width, size.height - offset);
      canvas.drawLine(start, end, halo);
      canvas.drawLine(start, end, line);
    }
  }

  @override
  bool shouldRepaint(covariant _GripPainter oldDelegate) => false;
}
