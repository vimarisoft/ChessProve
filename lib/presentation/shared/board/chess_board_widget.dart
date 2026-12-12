// presentation/shared/widgets/chess_board_widget.dart

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/presentation/shared/board/board_widget_params.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/engine/engine_notifier.dart';
import 'package:chess_prove/presentation/shared/engine/engine_state.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';
import 'package:chess_prove/presentation/shared/utils/engine_arrow_shapes.dart';

/// A thin wrapper around chessground's [Chessboard] that standardizes
/// sizing, controller lifecycle, and shape handling for every screen that
/// needs a board the user can potentially interact with.
///
/// Callers describe the position and interactivity they want via
/// [BoardWidgetParams] — a package-agnostic description of "what to show and
/// whether it accepts input" — and this widget is the only place in the app
/// that translates that into chessground's own types ([GameData],
/// [ChessboardController]). Since every position in this app is standard
/// chess, legal moves, side to move, and check state are derived here
/// directly from the FEN in [params] via `chess_utils` whenever
/// [BoardWidgetParams.interactive] is true. No other part of the app needs
/// to import chessground types to render or drive a board.
///
/// ## Controller lifecycle
///
/// chessground's [Chessboard] widget is driven by a [ChessboardController]
/// that the caller owns: the board reads its position, side to move, and
/// legal moves from whatever [GameData] was last pushed into the controller
/// via [ChessboardController.updatePosition]. This widget creates exactly
/// one controller for its whole lifetime (in [State.initState]) and disposes
/// it in [State.dispose].
///
/// ## Interactive vs. momentarily frozen vs. always read-only
///
/// Set [BoardWidgetParams.interactive] to `true` to make the board
/// interactive for whichever side is to move in [BoardWidgetParams.fen].
/// Set it to `false` to freeze the board (e.g. while a feedback banner is
/// shown) — this widget keeps its controller alive across that transition,
/// so switching [params] between interactive and frozen on the *same*
/// widget instance is a supported, cheap operation.
///
/// For a board that is **never** interactive for its entire lifetime (e.g. a
/// small preview thumbnail in a list row), use [StaticChessBoardWidget]
/// instead — it renders chessground's `StaticChessboard` and never
/// allocates a controller, which matters when many instances are shown at
/// once in a scrollable list.
///
/// ## Sizing
///
/// The board size is determined as follows:
/// - If the parent widget imposes a finite maximum width (e.g. inside a
///   [SizedBox]), that width is used to keep the board square.
/// - Otherwise, the board size is calculated as screen width × [sizeFactor].
///
/// ## Engine arrows
///
/// When the global engine toggle ([engineEnabledProvider]) is on and live
/// analysis is available for the current FEN ([engineProvider]), proportional
/// arrows for the current best variants are overlaid on top of any
/// externally supplied [shapes] (e.g. solution arrows, browse highlights).
class ChessBoardWidget extends ConsumerStatefulWidget {
  /// Fraction of screen width the board should occupy. Defaults to 0.9.
  /// Only used when the parent does not impose a finite width constraint.
  final double sizeFactor;

  /// What to display and whether it accepts input. See [BoardWidgetParams].
  final BoardWidgetParams params;

  final Side orientation;

  /// Shapes drawn on top of the board (arrows, circles) supplied by the
  /// caller — independent of any moves the user draws interactively on the
  /// board itself.
  final ISet<Shape>? shapes;

  /// Called after the user completes a move, including after a promotion
  /// piece has been picked — chessground resolves promotion internally and
  /// calls this exactly once per move, with `move.promotion` already set.
  /// Has no effect while `params.interactive` is false.
  final void Function(Move move, {bool? viaDragAndDrop})? onMove;

  /// Whether proportional engine arrows are drawn when the global engine
  /// toggle is on. Disabled in phases where the board's [params.fen] is a
  /// synthetic turn-flipped FEN that differs from the analysis panel's FEN.
  final bool showEngineArrows;

  const ChessBoardWidget({
    required this.params,
    required this.orientation,
    this.onMove,
    this.shapes,
    this.sizeFactor = 0.9,
    this.showEngineArrows = true,
    super.key,
  });

  @override
  ConsumerState<ChessBoardWidget> createState() => _ChessBoardWidgetState();
}

class _ChessBoardWidgetState extends ConsumerState<ChessBoardWidget> {
  late final ChessboardController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ChessboardController(game: _gameDataFrom(widget.params));
  }

  @override
  void didUpdateWidget(covariant ChessBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // BoardWidgetParams has no value equality, so any rebuild with a fresh
    // instance — including a transition to/from a frozen board — pushes an
    // update. chessground only re-renders squares that actually changed, so
    // this is cheap even when nothing visible moved.
    _controller.updatePosition(_gameDataFrom(widget.params));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Translates the package-agnostic [BoardWidgetParams] into chessground's
  /// [GameData], parsing [BoardWidgetParams.fen] to derive side to move,
  /// legal moves, and check state — all standard-chess computations, since
  /// this app has no variant support. Falls back to a frozen, empty
  /// [GameData] if the FEN cannot be parsed, rather than throwing.
  GameData _gameDataFrom(BoardWidgetParams params) {
    Position? pos;
    try {
      pos = Chess.fromSetup(Setup.parseFen(params.fen));
    } catch (_) {
      // Malformed FEN: render read-only rather than crash.
    }

    final interactive = params.interactive && pos != null;

    return GameData(
      fen: params.fen,
      playerSide: interactive ? PlayerSide.both : PlayerSide.none,
      sideToMove: pos?.turn ?? Side.white,
      validMoves: interactive ? chess_utils.buildValidMoves(pos) : const {},
      kingSquareInCheck: pos == null
          ? null
          : chess_utils.kingSquareInCheck(pos),
      lastMove: params.lastMove == null
          ? null
          : chess_utils.moveFromGameMove(params.lastMove!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = ref.watch(engineEnabledProvider);
    final engineState = (isEnabled && widget.showEngineArrows)
        ? ref.watch(engineProvider(widget.params.fen))
        : const EngineState();

    final allShapes = ISet<Shape>({
      ...?widget.shapes,
      if (isEnabled &&
          widget.showEngineArrows &&
          {
            EngineStatus.analyzing,
            EngineStatus.ready,
          }.contains(engineState.status))
        ...buildProportionalArrows(variants: engineState.variants),
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        double boardSize;
        // If the parent imposes a finite width, use it (square board).
        if (constraints.maxWidth.isFinite && constraints.maxWidth > 0) {
          boardSize = constraints.maxWidth;
        } else {
          // Otherwise fall back to screen-based sizing.
          boardSize = MediaQuery.of(context).size.width * widget.sizeFactor;
        }
        return Align(
          alignment: Alignment.topCenter,
          child: Chessboard(
            size: boardSize,
            controller: _controller,
            orientation: widget.orientation,
            onMove: widget.onMove,
            shapes: allShapes.unlock,
            settings: const ChessboardSettings(dragFeedbackScale: 1.0),
            annotations:
                widget.params.lastMove == null || !widget.params.showAnnotations
                ? {}
                : widget.params.lastMove!.chessgroundAnnotation,
          ),
        );
      },
    );
  }
}
