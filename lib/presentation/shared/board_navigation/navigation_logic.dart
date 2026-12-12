// presentation/shared/board/exploration_logic.dart

import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/presentation/shared/board_navigation/explorable_game_navigation_state.dart';
import 'package:chess_prove/presentation/shared/board_navigation/game_navigation_state.dart';
import '../../../domain/entities/game_move.dart';
import 'branch_state.dart';

/// Pure, stateless helpers that drive the normal navigation and the
///  free-exploration branch shared by
/// every board screen that lets the user navigate a game and optionally
/// deviate from a fixed game line
/// (blunder review, opening position detail, ...).
///
/// None of these methods hold state: they take the current [BranchState]
/// or [GameNavigationState]
/// plus whatever inputs are needed and return either a new [BranchState]
/// or [GameNavigationState]
/// or an [ExplorationMoveOutcome] describing what the caller (a Riverpod
/// notifier) should do next. Moves reaching [tryApplyMove] are expected to
/// already be fully resolved — including promotion, which chessground's
/// board widget resolves internally before ever calling back into
/// application code — so this class only has to decide whether a move is
/// legal, not whether it still needs more information from the user.
/// Callers remain responsible for board-specific concerns that are not part
/// of the exploration model itself — e.g. normalizing chessground's castling
/// notation via `chess_utils.normalizeCastling` before a move reaches this
/// class.
class NavigationLogic {
  // ── Initial state ───────────────────────────────────────────────────────

  /// Builds the initialized [GameNavigationState] for a navigable game.
  ///
  /// - Resolves the focus index (the important move's position in [allMoves]).
  /// - Sets `browseIndex` one step before the focus so the board shows the
  ///   position *before* the important move was played.
  /// - Parses the best-move arrow and the important [Position] from [fen].
  /// - Stores [gameMove] on the resulting state so presentation widgets can
  ///   read player/result/annotation data from the state itself, without a
  ///   separately-threaded copy.
  static GameNavigationState buildInitialState(
    Game game,
    GameMove gameMove,
    List<GameMove> allMoves,
  ) {
    final fenBefore = chess_utils.computeFenBefore(
      gameMove,
      allMoves,
      initialFen: game.initialFen,
    );
    // focusIndex: the  important move itself (the move we want the user to find).
    final focusIndex = allMoves.indexWhere(
      (m) =>
          m.moveNumber == gameMove.moveNumber &&
          m.halfMove == gameMove.halfMove,
    );

    // browseIndex: one before focusIndex — the position *before* the important move.
    final browseIndex = focusIndex - 1;
    final browseLastMove = browseIndex >= 0 ? allMoves[browseIndex] : null;

    return GameNavigationState(
      browseFen: fenBefore,
      browseIndex: browseIndex,
      focusIndex: focusIndex,
      game: game,
      moves: allMoves,
      browseLastMove: browseLastMove,
    );
  }

  /// Returns the active branch, seeding one first if the user is not exploring.
  ///
  /// A new branch starts at the current `browseIndex`: the game moves up to
  /// and including that index become its fixed prefix.
  static BranchState getOrStartBranch(ExplorableGameNavigationState state) {
    if (state.branchState.isActive) return state.branchState;
    final baseMoves = state.moves.sublist(0, state.browseIndex + 1);
    return state.branchState.copyWith(
      branchIndex: state.browseIndex,
      branchMoves: baseMoves,
    );
  }

  // ── Navigation ──────────────────────────────────────────────────────────

  /// Navigates the board to [newIndex] in the active move list [state.navigatorMoves].
  ///
  /// - In exploration the active list is
  ///   `state.exploration.branchMoves`; otherwise  it is the
  ///   original game `state.moves`.
  /// - If [newIndex] is at or before the branch's divergence point while
  ///   exploring, the exploration branch is discarded
  static GameNavigationState goTo(GameNavigationState state, int newIndex) {
    final activeMoves = state.navigatorMoves;
    final clamped = newIndex.clamp(-1, activeMoves.length - 1);
    if (clamped == state.browseIndex) return state;

    // ── Exit exploration when navigating back to the game line ────────────
    if (state is ExplorableGameNavigationState) {
      final branchIdx = state.branchState.branchIndex;
      if (state.isExploring && branchIdx != null && clamped <= branchIdx) {
        return exitExplorationAt(state, clamped);
      }
    }

    // ── Normal navigation ───────────────────────────────────────────────
    final fen = chess_utils.fenAfterIndex(
      clamped,
      activeMoves,
      initialFen: state.initialFen,
    );
    final lastMove = clamped >= 0 ? activeMoves[clamped] : null;

    return state.copyWith(
      browseIndex: clamped,
      browseFen: fen,
      browseLastMove: lastMove,
    );
  }

  static ExplorableGameNavigationState exitExploration(
    ExplorableGameNavigationState state,
  ) {
    return exitExplorationAt(state, state.focusIndex - 1);
  }

  /// Exits exploration and lands on [targetIndex] in the original game
  /// `moves` list. Also used internally by [goTo] when navigation crosses
  /// back over the branch point.

  static ExplorableGameNavigationState exitExplorationAt(
    ExplorableGameNavigationState state,
    int targetIndex,
  ) {
    final clamped = targetIndex.clamp(-1, state.moves.length - 1);
    final fen = chess_utils.fenAfterIndex(
      clamped,
      state.moves,
      initialFen: state.initialFen,
    );
    final lastMove = clamped >= 0 ? state.moves[clamped] : null;

    return state.copyWith(
      browseFen: fen,
      browseIndex: clamped,
      browseLastMove: lastMove,
      clearExploration: true,
    );
  }

  ///
  /// Appends a new move to the end of a game, not a exploring  move
  /// but a new move of the main line.  Useful for trainers.
  static GameNavigationState appendMove(GameNavigationState state, move) {
    final uci = chess_utils.moveToUci(move);
    final fenBefore = state.browseFen;
    final fenAfter = chess_utils.fenAfterMove(fenBefore, uci);
    if (fenAfter == null) return state;

    final playerMove = chess_utils.buildGameMove(uci: uci, fen: fenBefore);
    final newHistory = [...state.navigatorMoves, playerMove];

    final newState = state.copyWith(
      browseFen: fenAfter,
      browseIndex: newHistory.length - 1,
      moves: newHistory,
    );
    return newState;
  }

  static GameMove? getGameMoveOfNextMoveFlippingTurn(
    GameNavigationState state,
    move,
  ) {
    final uci = chess_utils.moveToUci(move);
    final fenBefore = chess_utils.flipTurnInFen(state.browseFen);
    final fenAfter = chess_utils.fenAfterMove(fenBefore, uci);
    if (fenAfter == null) return null;

    final playerMove = chess_utils.buildGameMove(uci: uci, fen: fenBefore);
    return playerMove;
  }
  // ── Unified move application ─────────────────────────────────────────────

  /// Single entry point for handling a move played on the board while in (or
  /// about to enter) exploration mode.
  ///
  /// behavior:
  ///
  /// 1. Rejects the move if it is illegal in [currentPosition].
  /// 2. If it repeats the next move of the active line (game or branch),
  ///    advances with [goTo] instead of changing anything.
  /// 3. Otherwise seeds a branch if needed, drops any branch moves after the
  ///    current position and appends the new move.
  ///
  /// [move] is expected to be fully resolved (promotion already set if
  /// applicable) and to already have chessground-specific quirks handled by
  /// the caller (castling normalized).
  static ExplorableGameNavigationState tryApplyMove({
    required ExplorableGameNavigationState state,

    required NormalMove move,
  }) {
    final currentPosition = chess_utils.positionFromFen(state.browseFen);
    if (!currentPosition.isLegal(move)) {
      throw ArgumentError('illegal move: $move');
    }

    // Fast path: repeating the next move of the active line just navigates
    // forward, so no branch is opened and no continuation is discarded.
    final nextIndex = state.browseIndex + 1;
    if (nextIndex < state.navigatorMoves.length) {
      final nextMove = currentPosition.parseSan(
        state.navigatorMoves[nextIndex].san,
      );
      if (nextMove is NormalMove &&
          chess_utils.sameMove(move, nextMove, currentPosition)) {
        return goTo(state, nextIndex) as ExplorableGameNavigationState;
      }
    }

    final branch = getOrStartBranch(state);
    final newPosition = currentPosition.playUnchecked(move);
    final san = chess_utils.sanFromMove(move, currentPosition);
    final moveNumber = currentPosition.fullmoves;
    final halfMove = currentPosition.turn == Side.white ? 0 : 1;

    final syntheticMove = GameMove.exploration(
      san: san,
      moveNumber: moveNumber,
      halfMove: halfMove,
    );
    // Keep only the moves up to the current position, replacing the rest.
    final newBranchMoves = [
      ...branch.branchMoves.sublist(0, state.browseIndex + 1),
      syntheticMove,
    ];
    return state.copyWith(
      branchState: branch.copyWith(branchMoves: newBranchMoves),
      browseFen: newPosition.fen,
      browseIndex: newBranchMoves.length - 1,
      browseLastMove: syntheticMove,
    );
  }
}
