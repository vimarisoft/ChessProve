// presentation/blunder/blunder_board_screen.dart

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/blunder_review/blunder_arrows_visibility.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_chess_board_detail_layout.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_controller.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_navigator_bar.dart';
import 'package:chess_prove/presentation/shared/utils/blunder_arrow_shapes.dart';
import 'package:chess_prove/presentation/shared/widgets/blunder_analysis_panel.dart';

import 'package:chess_prove/presentation/shared/engine/engine_panel_widget.dart';
import 'package:chess_prove/presentation/shared/widgets/game_info/game_info_header.dart';

import '../shared/board/simple_board_providers.dart';
import '../shared/board/chess_board_widget.dart';

import 'blunder_review_board_notifier.dart';
import 'blunder_board_state.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderDetailBody
// ─────────────────────────────────────────────────────────────────────────────

/// The full blunder-review UI without a surrounding [Scaffold].
///
/// This widget can be embedded in two contexts:
///
/// 1. **Tablet**: placed directly in the [AdaptiveMasterDetail] detail panel,
///    which owns the [Scaffold] and the unified [AdaptiveMasterDetailAppBar].
/// 2. **Phone**: pushed by [AdaptiveMasterDetail] inside [_PhoneDetailScreen],
///    which also provides the [Scaffold] and the same unified AppBar.
///
/// In both cases all AppBar actions (reviewed toggle, solution arrows, engine,
/// board flip, Lichess link) live in the shared [AdaptiveMasterDetailAppBar]
/// built by [BlunderReviewScreen]. This widget is therefore purely a
/// rendering body — it contains no AppBar, no navigation controls, and no
/// toolbar strip of its own.
///
/// ## Inputs
///
/// The three required parameters are computed once by [_BlunderDetailWrapper]
/// (defined in `blunder_review_screen.dart`) before this widget is constructed:
///
/// - [gameMove]  — the blunder being reviewed, already enriched with full
///                 annotation data from the repository.
/// - [allMoves]  — every [GameMove] of the parent game, used by
///                 [blunderBoardProvider] to replay the position history.
/// - [fen]       — the FEN string of the position *before* [gameMove] was
///                 played, computed via `chess_utils.computeFenBefore`.
///
/// Passing these as constructor arguments (rather than loading them inside
/// this widget) keeps [BlunderDetailBody] stateless with respect to I/O and
/// makes the stable-provider-identity guarantee explicit: because all three
/// values are fixed for the lifetime of this widget instance, the Riverpod
/// family provider [blunderBoardProvider] is addressed by a stable key and
/// never accidentally recreated mid-session.
///
/// ## Layout strategy — board always fully visible
///
/// The internal layout switches based on the available space via
/// [LayoutBuilder]:
///
/// ```
/// Portrait / square  (width/height ≤ _kLandscapeRatio)
/// ┌─────────────────────────────┐
/// │  _BlunderInfoHeader         │  ← fixed height
/// ├─────────────────────────────┤
/// │  ChessBoardWidget           │  ← square, full width
/// ├─────────────────────────────┤
/// │  Expanded(SingleChildScroll)│  ← navigator, engine, feedback…
/// └─────────────────────────────┘
///
/// Landscape / wide  (width/height > _kLandscapeRatio)
/// ┌──────────────┬──────────────────────────┐
/// │              │  _BlunderInfoHeader       │
/// │  Chess board │  BoardNavigatorBar      │
/// │  (square,    │  EnginePanelWidget        │
/// │   full       │     │
/// │   height)    │  _AnalysisPanel           │
/// │              │  (scrollable column)      │
/// └──────────────┴──────────────────────────┘
/// ```
///
/// In the landscape layout the board always occupies `min(w, h)` pixels on
/// each side, so it is never clipped and never requires scrolling.
///

class BlunderDetailBody extends ConsumerWidget {
  /// The blunder move selected in the master list.
  ///
  /// This is the "raw" [GameMove] as delivered by `AdaptiveMasterDetail`'s
  /// `detailBuilder` — it may have incomplete annotation data until
  /// [blunderReviewBoardNotifierProvider] enriches it from the repository.
  /// Rendering always reads the enriched version from the watched
  /// [BlunderBoardState.gameMove], never from this field directly.
  final GameMove gameMove;

  const BlunderDetailBody({super.key, required this.gameMove});

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // [blunderReviewBoardNotifierProvider] is a Riverpod family keyed only
    // on the raw [GameMove] passed in by the master list — the same value
    // `AdaptiveMasterDetail` uses to key its own `KeyedSubtree`, so the
    // provider identity is stable for the lifetime of this widget instance.
    // Its async build() resolves the game, the full move list, and the FEN
    // from the repository before the board can be shown.
    final asyncBoardState = ref.watch(blunderReviewBoardProvider(gameMove));

    return asyncBoardState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Text(error.toString(), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.refresh),
              label: Text(l10n.actionRetry),
              onPressed: () =>
                  ref.invalidate(blunderReviewBoardProvider(gameMove)),
            ),
          ],
        ),
      ),
      data: (boardState) => _buildReady(context, boardState, ref),
    );
  }

  /// Renders the full board detail UI once
  /// [blunderReviewBoardNotifierProvider] has resolved successfully.
  Widget _buildReady(
    BuildContext context,
    BlunderBoardState boardState,
    WidgetRef ref,
  ) {
    debugPrint(
      'boardState.gameMove en _buildReady: ${boardState.gameMove.hashCode}',
    );

    //we need watch because we pass a notifier method to the navigation bar, and read does not maintain
    //the notifier undisposed
    final boardNotifier = ref.read(
      blunderReviewBoardProvider(gameMove).notifier,
    );

    // ── Board providers ────────────────────────────────────────────────────
    final boardOrientation = ref.watch(
      boardOrientationProvider(boardState.gameMove.game),
    );
    debugPrint("game en board: ${boardState.gameMove.game}");

    final showArrow = ref.watch(blunderArrowsVisibilityProvider);

    // ── Shapes ────────────────────────────────────────────────────────────
    //
    // 1. Solution arrows — red = blunder move, green = best move.
    //    Visible when the navigator is unlocked, the arrow toggle is on, and
    //    the board is at the problem position.

    final showSolutionArrows =
        (!boardState.navigatorLocked) && showArrow && boardState.atProblem;

    final arrowShapes = showSolutionArrows && boardState.blunderMove != null
        ? buildBlunderArrowShapes(boardState.blunderMove!, boardState.bestMove)
        : <Shape>{};

    final allShapes = ISet<Shape>({...arrowShapes});

    // ── Board params ─────────────────────────────────────────────────────────
    //
    // [BoardWidgetParams] wires the chess board to the notifier: it reports
    // whatever position should currently be displayed and whether the board
    // should accept input at all. Promotion is resolved internally by
    // chessground before onMove is ever called, so no promotion state needs
    // to be threaded through here.
    final params = boardNotifier.buildBoardWidgetParams();

    // ── Composable sub-widgets ─────────────────────────────────────────────
    //
    // Built once here and shared across the two layout variants to avoid
    // duplicating builder logic inside each layout class.

    final infoHeader = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // game may be null after deserialization; GameInfoHeader already tolerates it.
        GameInfoHeader(game: boardState.gameMove.game),
      ],
    );

    final panelContent = _buildPanelContent(boardState: boardState);

    return AdaptiveChessBoardDetailLayout(
      boardTop: infoHeader,
      board: ChessBoardWidget(
        params: params,
        orientation: boardOrientation ? Side.white : Side.black,
        shapes: allShapes,
        onMove: onMove(boardNotifier),
      ),
      boardBottom: BoardNavigatorBar.explorable(
        state: boardState,
        onGoTo: boardNotifier.goTo,
        layout: BoardNavigatorLayout.auto,
      ),
      rightPanel: panelContent,
    );
  }

  /// Builds the content rendered below (portrait) or beside (landscape) the
  /// chess board. Scrolling is handled by the layout.
  ///
  /// Contains, in order:
  /// 1. [EnginePanelWidget] — Stockfish evaluation bar and best move.
  /// 2. [BlunderAnalysisPanel] — judgment comment and suggested variation,
  ///    shown only at the error position.
  Widget _buildPanelContent({required BlunderBoardState boardState}) {
    return Column(
      children: [
        EnginePanelWidget(fen: boardState.browseFen),
        // if (boardState.atProblem)
        BlunderAnalysisPanel(
          gameMove: boardState.gameMove,
          annotation: boardState.gameMove.gameMoveAnnotation,
        ),
      ],
    );
  }
}
