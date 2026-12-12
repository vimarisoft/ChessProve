// presentation/blunder_review/blunder_review_board_notifier.dart

import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;

import 'package:chess_prove/presentation/shared/board/board_widget_params.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_with_navigator_controller.dart';
import 'package:chess_prove/presentation/shared/board_navigation/navigation_logic.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../domain/entities/game_move.dart';
import '../../data/repositories/database_repository_provider.dart';
import 'blunder_board_state.dart';

part 'blunder_review_board_notifier.g.dart';

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Manages all board logic for the blunder-review screen.
///
/// This is an asynchronous Riverpod **family** notifier keyed on a single
/// raw [GameMove] — the item selected in the master list, as delivered by
/// `AdaptiveMasterDetail`'s `detailBuilder`. That item may carry incomplete
/// annotation data (it can come from a summary query), so [build] resolves
/// the parent game, the full move list, and the enriched move from the
/// repository before the board can be shown.
///
/// ### Why asynchronous
///
/// Unlike its trainer counterpart (`BlunderTrainerBoardNotifier`, which
/// already has `(gameMove, allMoves, fen)` fully resolved on hand and stays
/// synchronous), this screen only starts with a `GameMove` and must reach
/// out to the repository first. Keying the family on the raw `GameMove`
/// alone — rather than on the resolved triple — lets any part of the screen
/// (the detail body, the AppBar actions) address the exact same provider
/// instance from just the item the master list already gives them, with no
/// bridge or "mailbox" provider required to pass the resolved arguments
/// around.
///

@riverpod
class BlunderReviewBoardNotifier extends _$BlunderReviewBoardNotifier
    implements BoardWithNavigatorController {
  @override
  Future<BlunderBoardState> build(GameMove gameMove) async {
    debugPrint(
      'game move en board notifier: ${gameMove.hashCode}.  su game: ${gameMove.game?.id}',
    );

    final db = ref.read(databaseRepositoryProvider);
    final moves = await db.getGameMoves(gameMove.gameId);
    if (gameMove.game == null) {
      throw Exception("No game found");
    }
    final baseState = NavigationLogic.buildInitialState(
      gameMove.game!,
      gameMove,
      moves,
    );

    final fenBefore = chess_utils.computeFenBefore(
      gameMove,
      moves,
      initialFen: gameMove.game?.initialFen,
    );
    // Parse the problem position and Stockfish best move. Wrapped in try/catch
    // because FEN or annotation data may occasionally be malformed.
    Position? problemPosition;
    Move? bestMove;
    try {
      problemPosition = Chess.fromSetup(Setup.parseFen(fenBefore));
      bestMove = chess_utils.parseBestMove(gameMove, fenBefore);
    } catch (_) {}

    return BlunderBoardState(
      gameMove: gameMove,
      game: gameMove.game!,

      browseFen: baseState.browseFen,
      browseIndex: baseState.browseIndex,
      focusIndex: baseState.focusIndex,
      moves: baseState.moves,
      browseLastMove: baseState.browseLastMove,

      blunderMove: chess_utils.computeArrow(
        gameMove,
        moves,
        initialFen: gameMove.game?.initialFen,
      ),
      bestMove: bestMove,
      problemPosition: problemPosition,
    );
  }

  // ── Navigation ────────────────────────────────────────────────────────────

  @override
  void goTo(int newIndex) {
    final newState =
        NavigationLogic.goTo(state.requireValue, newIndex) as BlunderBoardState;

    state = AsyncData(newState);
  }

  // ── Move handling ────────────────────────────────────────────────────────

  @override
  bool onUserMove(NormalMove move) {
    final myState = state.value;
    if (myState == null) {
      return false;
    }
    final result =
        NavigationLogic.tryApplyMove(state: myState, move: move)
            as BlunderBoardState;

    state = AsyncData(result);
    return true;
  }

  // ── ExplorationBoardController ──────────────────────────────────────────

  @override
  BoardWidgetParams buildBoardWidgetParams() {
    final myState = state.value;
    if (myState == null) {
      return BoardWidgetParams(fen: chess_utils.initialFen, interactive: false);
    }
    return BoardWidgetParams(
      fen: myState.browseFen,
      interactive: true,
      lastMove: myState.browseLastMove,
    );
  }
}
