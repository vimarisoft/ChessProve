import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/presentation/shared/board/chess_board_widget.dart';
import 'package:chess_prove/presentation/shared/board/eval_bar.dart';
import 'package:chess_prove/presentation/shared/board/player_info_bar.dart';
import 'package:chess_prove/presentation/shared/board/resizable_board_area.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';

// ── Layout threshold ──────────────────────────────────────────────────────────

/// Default minimum width of the detail panel (in logical pixels) at which the
/// two-column layout is activated.
///
/// Below this threshold (phone full-screen or very narrow tablet panel) the
/// single-column layout is used instead. The value is intentionally lower
/// than [kTabletBreakpoint] because on tablet the detail panel only receives
/// ~60 % of the screen width, so we react to the panel's own width via
/// [LayoutBuilder] rather than the full screen width.
const double _kTwoColumnThreshold = 460.0;

/// Default fraction of total width used for the left column (board column) in two-column mode.
const double _kBoardWidthFraction = 0.45;

/// Default maximum height that the chess board can occupy, expressed as a
/// fraction of the total available height (`constraints.maxHeight`).
const double _kMaxHeightFactor = 0.6;

/// Minimum width reserved for rightPanel in two-column mode, so a manual
/// board resize can never shrink it to zero.
const double _kMinRightPanelWidth = 200.0;

/// Height reserved for [AdaptiveChessBoardDetailLayout.boardBottom]: the
/// two-line [BoardNavigatorBar] (chip strip plus transport row), its tallest
/// layout. Used to decide whether it fits and whether it can stay pinned.
const double _kBoardBottomHeight = 96.0;

/// Minimum height the scrollable panel must keep for [boardBottom] to stay
/// pinned above it in single-column mode.
const double _kMinPanelHeight = 200.0;

/// Smallest board side (in logical pixels) for which the player bars and
/// [AdaptiveChessBoardDetailLayout.boardBottom] are still worth showing.
/// Below it they are dropped so the board can keep its room.
const double _kMinSideForExtras = 160.0;

///
/// Adaptive layout for a chess board with a right panel and optional bottom bar.
///
/// - On narrow screens (width < [breakpoint]): single column: boardTop → player
///   info + board + eval bar → rightPanel → bottomBar.
/// - On wide screens (width >= [breakpoint]): two columns:
///   left column: boardTop + player info + board + eval bar (square board,
///   width = [widthFraction] of total width); right column: rightPanel
///   (expands, scrolls independently); bottomBar (if provided) is placed
///   below the row, spanning full width.
///
/// The board itself is automatically constrained to a square; the eval bar
/// and player info bars are derived from [board] directly (see below), so
/// callers never build them separately.
///
/// ## Scrolling
///
/// This layout owns all scrolling. Callers pass plain content in [rightPanel]
/// and [boardBottom]: no scroll views, [ListView] or [Expanded].
///
/// - Single column: the board stays fixed. If enough height remains below it,
///   [boardBottom] is pinned and only [rightPanel] scrolls; otherwise both
///   scroll together.
/// - Two columns: [boardBottom] sits under the board and [rightPanel] scrolls
///   on its own.
class AdaptiveChessBoardDetailLayout extends StatefulWidget {
  /// Widget displayed above the board (e.g. exploration return chip).
  /// Rendered above the top [PlayerInfoBar], i.e. further from the board.
  final Widget? boardTop;

  /// The chess board. Taking the concrete widget (rather than a generic
  /// [Widget]) rather than a bare params object lets this layout read
  /// [ChessBoardWidget.params] and [ChessBoardWidget.orientation] directly,
  /// so the player info bars and eval bar are always built from the exact
  /// same data the board itself is showing — never a second copy that could
  /// drift out of sync.
  final ChessBoardWidget board;

  /// Content displayed to the right of the board in two-column mode,
  /// or below the board in single-column mode. Must not scroll by itself:
  /// the layout wraps it in a scroll view.
  final Widget rightPanel;

  /// /// Optional content (e.g. [BoardNavigatorBar]) matching the board's width.
  /// In two-column mode it sits under the board; in single-column mode it is
  /// pinned above [rightPanel] when there is room, otherwise it scrolls with
  /// it. Must not scroll by itself.
  final Widget? boardBottom;

  /// Optional bar pinned at the bottom (e.g. move navigator, game selector).
  final Widget? bottomBar;

  /// Minimum width to activate two-column layout. Default 460.0.
  final double breakpoint;

  /// Fraction of total width used for the left column (board column) in two-column mode.
  final double boardWidthFraction;

  /// Maximum height that the chess board can occupy, expressed as a fraction of
  /// the total available height (`constraints.maxHeight`).
  ///
  /// Applies only in **single-column** (portrait) mode, where the board shares
  /// vertical space with [boardTop], [boardBottom], and [bottomBar]. In
  /// **two-column** (landscape) mode this factor is not used at all: the board's
  /// height there is resolved dynamically from whatever space remains after
  /// [boardTop]/[boardBottom] have claimed their real (measured) height — see
  /// [_TwoColumnLayout].
  /// The remaining vertical space is distributed to the [rightPanel] and
  /// [bottomBar] automatically.
  ///
  /// ## Range
  /// * `0.0` – board height is forced to zero (not useful)
  /// * `1.0` – board can take the full available height (may cause overflow if
  ///   [boardTop] or [bottomBar] are present)
  /// * `0.7` (default) – a safe value that leaves ~30% for headers, toolbars,
  ///   and margins in most layouts.
  ///
  /// ## When to adjust
  /// - Increase the factor (e.g. `0.8`) if your [rightPanel] contains very little
  ///   content and you want a larger board.
  /// - Decrease the factor (e.g. `0.6`) if you have many fixed elements above or
  ///   below the board (like a tall [boardTop] or a [bottomBar] with multiple rows)
  ///   and experience clipping.
  final double maxHeightFactor;

  /// Minimum width reserved for [rightPanel] in two-column mode when the
  /// board is resized manually. Default 200.0.
  final double minRightPanelWidth;

  const AdaptiveChessBoardDetailLayout({
    super.key,
    this.boardTop,
    required this.board,
    required this.rightPanel,
    this.boardBottom,
    this.bottomBar,
    this.breakpoint = _kTwoColumnThreshold,
    this.boardWidthFraction = _kBoardWidthFraction,
    this.maxHeightFactor = _kMaxHeightFactor,
    this.minRightPanelWidth = _kMinRightPanelWidth,
  });

  @override
  State<AdaptiveChessBoardDetailLayout> createState() =>
      _AdaptiveChessBoardDetailLayoutState();
}

class _AdaptiveChessBoardDetailLayoutState
    extends State<AdaptiveChessBoardDetailLayout> {
  /// Side length requested by the user via drag. Null means "no manual
  /// resize yet, use the mode's computed default". Volatile: resets when
  /// this screen is disposed, by design (see class doc).
  double? _desiredSide;

  static const double _minSide = 160.0;

  void _onDrag(double dx, double defaultSide) {
    final base = _desiredSide ?? defaultSide;
    setState(() => _desiredSide = base + dx);
  }

  /// Remaining time for [side], read off the board's last move.
  ///

  /// The last move stores the clock of the side that moved and of its
  /// opponent, in centiseconds, after the mo
  Duration? _clockFor(Side side) {
    final lastMove = widget.board.params.lastMove;
    if (lastMove == null) return null;
    final isMover =
        side == Side.white && lastMove.isWhiteMove ||
        side == Side.black && lastMove.isBlackMove;
    final centis = isMover
        ? lastMove.clockCentis
        : lastMove.clockCentisOpponent;
    return centis == null ? null : Duration(milliseconds: centis * 10);
  }

  @override
  Widget build(BuildContext context) {
    final orientation = widget.board.orientation;
    final bottomSide = orientation;
    final topSide = orientation == Side.white ? Side.black : Side.white;
    final fen = widget.board.params.fen;

    final playerInfoTop = PlayerInfoBar(
      side: topSide,
      fen: fen,
      timeLeft: _clockFor(topSide),
      eval: widget.board.params.showAnnotations
          ? widget.board.params.lastMove?.evalOrMateAfterString
          : null,
    );
    final playerInfoBottom = PlayerInfoBar(
      side: bottomSide,
      fen: fen,
      timeLeft: _clockFor(bottomSide),
    );
    final evalBar = EvalBar(
      fen: fen,
      orientation: orientation,
      eval: widget.board.params.showAnnotations
          ? widget.board.params.lastMove?.evalAfterWithMateAsCp
          : null,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTwoColumn = constraints.maxWidth >= widget.breakpoint;

        final defaultSide = isTwoColumn
            ? constraints.maxWidth * widget.boardWidthFraction
            : constraints.maxWidth;

        if (isTwoColumn) {
          // Only the width preference is resolved here. The board's actual
          // square side is resolved inside _TwoColumnLayout, once boardTop/
          // boardBottom/player info have already claimed their real height
          // — no guessing.
          final maxWidthBound =
              constraints.maxWidth - widget.minRightPanelWidth;
          // Floor includes kEvalBarWidth so that `side = columnWidth -
          // kEvalBarWidth` (computed below in _TwoColumnLayout) can never
          // exceed columnWidth itself — otherwise the row overflows and the
          // grip becomes undraggable right at the point it's most needed.
          final double columnWidth = (_desiredSide ?? defaultSide).clamp(
            _minSide + kEvalBarWidth,
            math.max(_minSide + kEvalBarWidth, maxWidthBound),
          );

          return _TwoColumnLayout(
            boardTop: widget.boardTop,
            playerInfoTop: playerInfoTop,
            board: widget.board,
            playerInfoBottom: playerInfoBottom,
            boardBottom: widget.boardBottom,
            rightPanel: widget.rightPanel,
            bottomBar: widget.bottomBar,
            evalBar: evalBar,
            columnWidth: columnWidth,
            onDrag: (dx) => _onDrag(dx, defaultSide),
          );
        } else {
          // Single-column: board shares the same vertical Column as
          // rightPanel, so its height is capped to a safe fraction of the
          // total (maxHeightFactor) to guarantee rightPanel stays visible,
          // rather than measured dynamically like in two-column. The eval
          // bar's width is also carved out of the same width budget as the
          // board, since the two now sit side by side.
          final maxHeightBound = constraints.maxHeight * widget.maxHeightFactor;
          // The player bars share the height budget with the board and are
          // dropped when they would leave it too small.
          final showBars =
              maxHeightBound - kPlayerInfoBarHeight * 2 >= _kMinSideForExtras;
          final barsHeight = showBars ? kPlayerInfoBarHeight * 2 : 0.0;
          // Physical ceiling: what actually fits, with no floor — a short
          // screen may genuinely have less than _minSide worth of room.
          final physicalBound = math.min(
            constraints.maxWidth - kEvalBarWidth,
            maxHeightBound - barsHeight,
          );
          // _minSide still protects the user's manual drag from shrinking
          // the board below a usable size, but the final `math.min` below
          // makes the physical ceiling win when there simply isn't room —
          // so a short screen shrinks the board instead of overflowing.
          final desiredSide = (_desiredSide ?? defaultSide).clamp(
            _minSide,
            math.max(_minSide, physicalBound),
          );
          final side = math
              .max(0.0, math.min(desiredSide, physicalBound))
              .toDouble();
          final resizableBoard = ResizableBoardArea(
            board: widget.board,
            side: side,
            trailing: evalBar,
            trailingWidth: kEvalBarWidth,
            onDrag: (dx) => _onDrag(dx, defaultSide),
          );
          return _SingleColumnLayout(
            boardTop: widget.boardTop,
            playerInfoTop: showBars ? playerInfoTop : null,
            board: resizableBoard,
            playerInfoBottom: showBars ? playerInfoBottom : null,
            boardBottom: widget.boardBottom,
            boardSide: side,
            rightPanel: widget.rightPanel,
            bottomBar: widget.bottomBar,
          );
        }
      },
    );
  }
}

// Single column: stack everything vertically.
class _SingleColumnLayout extends StatelessWidget {
  final Widget? boardTop;
  final Widget? playerInfoTop;
  final Widget board; // already a ResizableBoardArea (board + eval bar + grip)
  final Widget? playerInfoBottom;
  final Widget? boardBottom;
  final double boardSide; // board's square side only (not including eval bar)
  final Widget rightPanel;
  final Widget? bottomBar;

  const _SingleColumnLayout({
    required this.boardTop,
    required this.playerInfoTop,
    required this.board,
    required this.playerInfoBottom,
    required this.boardBottom,
    required this.boardSide,
    required this.rightPanel,
    required this.bottomBar,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ?boardTop,
        // Player bars, board, and eval bar share one fixed-width container
        // so they align against the same left edge instead of each being
        // centered independently within the full-width Column.
        Center(
          child: SizedBox(
            width: boardSide + kEvalBarWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (playerInfoTop != null)
                  SizedBox(width: boardSide, child: playerInfoTop),
                board,
                if (playerInfoBottom != null)
                  SizedBox(width: boardSide, child: playerInfoBottom),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: _SingleColumnPanel(
            boardBottom: boardBottom,
            boardSide: boardSide,
            rightPanel: rightPanel,
          ),
        ),
        ?bottomBar,
      ],
    );
  }
}

/// Area under the board in single-column mode.
///
/// Pins [boardBottom] above the scrolling [rightPanel] when the free height
/// leaves at least [_kMinPanelHeight] for the panel; otherwise both scroll
/// together so the board keeps its room.
class _SingleColumnPanel extends StatelessWidget {
  final Widget? boardBottom;
  final double boardSide;
  final Widget rightPanel;

  const _SingleColumnPanel({
    required this.boardBottom,
    required this.boardSide,
    required this.rightPanel,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = boardBottom;
    // Same width and left edge as the board, so both line up.
    final navigator = bottom == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Center(
              child: SizedBox(
                width: boardSide + kEvalBarWidth,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(width: boardSide, child: bottom),
                ),
              ),
            ),
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final pinned =
            navigator != null &&
            constraints.maxHeight - _kBoardBottomHeight >= _kMinPanelHeight;

        if (pinned) {
          return Column(
            children: [
              navigator,
              Expanded(child: SingleChildScrollView(child: rightPanel)),
            ],
          );
        }
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [?navigator, rightPanel],
          ),
        );
      },
    );
  }
}

// Two columns: left (board) fixed width, right (rightPanel) expands, bottom bar below.
class _TwoColumnLayout extends StatelessWidget {
  final Widget? boardTop;
  final Widget playerInfoTop;
  final ChessBoardWidget
  board; // raw board widget — resized inside this layout, not before
  final Widget playerInfoBottom;
  final Widget? boardBottom;
  final Widget rightPanel;
  final Widget? bottomBar;
  final Widget evalBar;

  /// Width of the reserved board column, resolved from available width alone
  /// (no dependency on boardTop/boardBottom's height — no circularity there).
  final double columnWidth;

  /// Forwarded to the internally-built [ResizableBoardArea] for manual resize.
  final ValueChanged<double> onDrag;

  const _TwoColumnLayout({
    required this.boardTop,
    required this.playerInfoTop,
    required this.board,
    required this.playerInfoBottom,
    required this.boardBottom,
    required this.rightPanel,
    required this.bottomBar,
    required this.evalBar,
    required this.columnWidth,
    required this.onDrag,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: columnWidth,
                child: Column(
                  children: [
                    ?boardTop,

                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, boardConstraints) {
                          // boardTop has already claimed its height; the rest
                          // is split between bars, navigator and board.
                          final fit = _fitBoard(
                            maxSide: columnWidth - kEvalBarWidth,
                            availableHeight: boardConstraints.maxHeight,
                            hasBottom: boardBottom != null,
                          );
                          final side = fit.side;
                          return Align(
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              width: side + kEvalBarWidth,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (fit.bars)
                                    SizedBox(width: side, child: playerInfoTop),
                                  ResizableBoardArea(
                                    board: board,
                                    side: side,
                                    trailing: evalBar,
                                    trailingWidth: kEvalBarWidth,
                                    onDrag: onDrag,
                                  ),
                                  if (fit.bars)
                                    SizedBox(
                                      width: side,
                                      child: playerInfoBottom,
                                    ),
                                  if (fit.bottom)
                                    SizedBox(width: side, child: boardBottom),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1, thickness: 1),
              Expanded(child: SingleChildScrollView(child: rightPanel)),
            ],
          ),
        ),
        ?bottomBar,
      ],
    );
  }
}

/// Chooses which extras fit in [availableHeight] and the resulting board
/// side. The player bars are dropped first, then the board's bottom widget;
/// the board itself only shrinks below [_kMinSideForExtras] when nothing
/// else can be given up.
({bool bars, bool bottom, double side}) _fitBoard({
  required double maxSide,
  required double availableHeight,
  required bool hasBottom,
}) {
  final minSide = math.min(_kMinSideForExtras, maxSide);
  for (final (bars, bottom) in [
    (true, hasBottom),
    (false, hasBottom),
    (false, false),
  ]) {
    final fixed =
        (bars ? kPlayerInfoBarHeight * 2 : 0) +
        (bottom ? _kBoardBottomHeight : 0);
    final side = math.min(maxSide, availableHeight - fixed);
    if (side >= minSide) return (bars: bars, bottom: bottom, side: side);
  }
  final side = math.max(0.0, math.min(maxSide, availableHeight));
  return (bars: false, bottom: false, side: side);
}
