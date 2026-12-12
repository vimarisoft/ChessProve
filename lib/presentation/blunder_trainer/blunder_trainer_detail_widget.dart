// presentation/blunder_trainer/blunder_trainer_detail_wrapper.dart

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/presentation/blunder_review/blunder_arrows_visibility.dart';
import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_board_state.dart';
import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_stats_row.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_chess_board_detail_layout.dart';

import 'package:chess_prove/presentation/shared/board/simple_board_providers.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_controller.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_navigator_bar.dart';
import 'package:chess_prove/presentation/shared/utils/blunder_arrow_shapes.dart';
import 'package:chess_prove/presentation/shared/widgets/blunder_analysis_panel.dart';
import 'package:chess_prove/presentation/shared/board/chess_board_widget.dart';
import 'package:chess_prove/presentation/shared/engine/engine_panel_widget.dart';
import 'package:chess_prove/presentation/shared/widgets/game_info/game_info_header.dart';

import 'blunder_trainer_board_notifier.dart';

import 'blunder_trainer_state.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerDetailWrapper
// ─────────────────────────────────────────────────────────────────────────────

/// Renders the chess board and move navigator for a single training position,
//// two phases for training:
///
/// - **[BlunderTrainerScreenPhase.puzzle]** (before the user answers): the board is
///   shown read-only at the training position with the user's actual move
///   drawn as an orange arrow ([BlunderTrainerBoardState.blunderMove], recolored).
///   `params.interactive` is forced to `false` regardless of what
///   [BlunderBoardNotifier.buildBoardWidgetParams] would otherwise report
///   (problem side only), keeping the board inert until the user commits to
///   an answer.
///
/// - **[BlunderTrainerScreenPhase.solved] / [BlunderTrainerScreenPhase.exploration]**
///   (after the user answers): [BlunderTrainerNotifier.answer] calls
///   `boardNotifier.unlockNavigator()`, which flips the phase to `solved`
///   with `navigatorUnlocked: true`. From this point the wrapper behaves
///   exactly like [BlunderDetailBody] in its solved/exploration phases:
///   - The move navigator is unlocked (back **and forward**, plus free
///     exploration).
///   - The board becomes interactive for both sides, so the user can play
///     out "what if" lines.
///   - [EnginePanelWidget] is shown (Stockfish analysis of [browseFen]).
///   - An "Back to game" chip appears during exploration.
///   - Board orientation can be flipped via [boardOrientationProvider].
///

class BlunderTrainerDetailWidget extends ConsumerStatefulWidget {
  /// The training position to display.
  final BlunderTrainerPosition position;

  /// Whether the user has already answered this position.
  ///
  /// Drives the read-only ↔ interactive transition: while `false`, the board
  /// shows only the orange user-move arrow with no interaction. Once `true`,
  /// [BlunderTrainerNotifier.answer] has already called `unlockNavigator()`
  /// on the underlying board provider, so this widget renders the
  /// solved/exploration UI.
  final bool isAnswered;

  const BlunderTrainerDetailWidget({
    super.key,
    required this.position,
    required this.isAnswered,
  });

  @override
  ConsumerState<BlunderTrainerDetailWidget> createState() =>
      _BlunderTrainerDetailWrapperState();
}

class _BlunderTrainerDetailWrapperState
    extends ConsumerState<BlunderTrainerDetailWidget> {
  @override
  void initState() {
    super.initState();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final position = widget.position;
    final gameMove = position.gameMove;
    final allMoves = position.allMoves;
    final fen = position.fen;
    final game = gameMove.game;

    final boardState = ref.watch(
      blunderTrainerBoardProvider(gameMove, allMoves, fen),
    );
    final boardNotifier = ref.read(
      blunderTrainerBoardProvider(gameMove, allMoves, fen).notifier,
    );
    final showBlunderArrows = ref.watch(blunderArrowsVisibilityProvider);

    final boardOrientation = game != null
        ? ref.watch(boardOrientationProvider(game))
        : true;

    // ── Shapes ────────────────────────────────────────────────────────────
    final shapes = _buildShapes(boardState, showBlunderArrows);

    // ── Board params ─────────────────────────────────────────────────────

    final params = boardNotifier.buildBoardWidgetParams();

    final board = ChessBoardWidget(
      params: params,
      orientation: boardOrientation ? Side.white : Side.black,
      shapes: shapes,
      onMove: onMove(boardNotifier),
    );

    final navigator = BoardNavigatorBar.explorable(
      state: boardState,
      onGoTo: boardNotifier.goTo,
      layout: BoardNavigatorLayout.auto,
      showAnnotations: params.showAnnotations,
    );

    return AdaptiveChessBoardDetailLayout(
      boardTop: GameInfoHeader(game: game),
      board: board,
      boardBottom: navigator,
      rightPanel: _BelowBoardContent(
        boardState: boardState,
        boardNotifier: boardNotifier,
        position: position,
        isAnswered: widget.isAnswered,
      ),
    );
  }

  // ── Shape building ─────────────────────────────────────────────────────────

  /// Builds the set of board overlays (arrows/circles)
  ISet<Shape> _buildShapes(
    BlunderTrainerBoardState boardState,
    bool showBlunderArrows,
  ) {
    final shapes = <Shape>{};

    // Orange "this is the move you played" arrow
    if (boardState.atFocusPosition &&
        boardState.blunderMove != null &&
        !boardState.isExploring) {
      if (boardState.phase == BlunderTrainerScreenPhase.puzzle ||
          !widget.position.isError) {
        shapes.add(
          Arrow(
            color: const Color(
              0xCCF57C00,
            ), // Material orange 800, semi-transparent
            orig: chess_utils.moveFrom(boardState.blunderMove!),
            dest: boardState.blunderMove!.to,
            scale: 0.8,
          ),
        );
      } else if (showBlunderArrows && widget.position.isError) {
        shapes.addAll(
          buildBlunderArrowShapes(boardState.blunderMove!, boardState.bestMove),
        );
      } else if (!widget.position.isError) {
        shapes.add(
          Arrow(
            color: Colors.green,
            orig: chess_utils.moveFrom(boardState.blunderMove!),
            dest: boardState.blunderMove!.to,
            scale: 0.8,
          ),
        );
      }
    }
    return ISet(shapes);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _BelowBoardContent
// ─────────────────────────────────────────────────────────────────────────────

/// Content shown below (portrait) or beside (landscape) the chess board:
/// the move navigator, and — once answered — the engine panel, the
/// exploration-return chip, and the error analysis panel.
class _BelowBoardContent extends StatelessWidget {
  final BlunderTrainerBoardState boardState;
  final BlunderTrainerBoardNotifier boardNotifier;
  final BlunderTrainerPosition position;
  final bool isAnswered;

  const _BelowBoardContent({
    required this.boardState,
    required this.boardNotifier,
    required this.position,
    required this.isAnswered,
  });

  @override
  Widget build(BuildContext context) {
    final gameMove = position.gameMove;
    final annotation = position.liveAnnotation ?? gameMove.gameMoveAnnotation;
    final hasTrainingStats = (annotation?.timesSeen ?? 0) > 0;

    return Column(
      children: [
        // ── Engine panel ────────────────────────────────────────────────
        // Only rendered once answered — see BlunderTrainerDetailWrapper doc
        // for why this is a hard "not rendered" rather than "disabled".
        if (isAnswered) EnginePanelWidget(fen: boardState.browseFen),

        // ── Error analysis + training stats ──────────────────────────────
        // Same visibility condition for both: only makes sense once
        // answered and for error positions.
        if (isAnswered &&
            position
                .isError // && boardState.atFocusPosition
                ) ...[
          BlunderAnalysisPanel(gameMove: gameMove, annotation: annotation),

          if (hasTrainingStats)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: BlunderTrainingStatsRow(annotation: annotation!),
            ),
        ],
      ],
    );
  }
}
