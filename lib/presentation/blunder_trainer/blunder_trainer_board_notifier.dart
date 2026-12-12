// presentation/blunder_trainer/blunder_trainer_board_notifier.dart

import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_board_state.dart';
import 'package:chess_prove/presentation/shared/board/board_widget_params.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_with_navigator_controller.dart';
import 'package:chess_prove/presentation/shared/board_navigation/navigation_logic.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../domain/entities/game_move.dart';

part 'blunder_trainer_board_notifier.g.dart';

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Manages all board logic for the blunder-trainer screen.
///
/// This is a synchronous Riverpod **family** notifier keyed on
/// `(gameMove, allMoves, fen)` — the trainer always has these three values
/// already resolved on hand, since each training position carries them
/// directly from the repository's training-batch query. Unlike its
/// counterpart on the review screen (`BlunderReviewBoardNotifier`), this
/// notifier never touches the repository itself.
///

/// ### Post-answer behavior
///
/// The trainer screen keeps the board read-only (with the user's played
/// move drawn as an orange arrow) until the user submits an answer; from
/// that point `BlunderTrainerNotifier.answer` calls [unlockNavigator] on
/// this notifier, moving the phase to `solved` exactly as the review screen
/// does once its puzzle is solved.

@riverpod
class BlunderTrainerBoardNotifier extends _$BlunderTrainerBoardNotifier
    implements BoardWithNavigatorController {
  @override
  BlunderTrainerBoardState build(
    GameMove gameMove,
    List<GameMove> allMoves,
    String fen,
  ) => _buildInitialState(gameMove, allMoves, fen);

  // ── Initial state ───────────────────────────────────────────────────────

  /// Builds the fully-initialized [BlunderTrainerBoardState] for a new puzzle.
  ///
  /// - Resolves the focus index (the blunder move's position in [allMoves]).
  /// - Sets `browseIndex` one step before the focus so the board shows the
  ///   position *before* the blunder was played.
  /// - Parses the best-move arrow and the problem [Position] from [fen].
  /// - Stores [gameMove] on the resulting state so presentation widgets can
  ///   read player/result/annotation data from the state itself, without a
  ///   separately-threaded copy.
  /// - Set showAnnotations to false to avoid giving clues
  static BlunderTrainerBoardState _buildInitialState(
    GameMove gameMove,
    List<GameMove> allMoves,
    String fen,
  ) {
    if (gameMove.game == null) {
      throw Exception("No game found");
    }
    // focusIndex: the blunder move itself (the move we want the user to find).
    final focusIndex = allMoves.indexWhere(
      (m) =>
          m.moveNumber == gameMove.moveNumber &&
          m.halfMove == gameMove.halfMove,
    );

    // browseIndex: one before focusIndex — the position *before* the blunder.
    final browseIndex = focusIndex - 1;
    final browseLastMove = browseIndex >= 0 ? allMoves[browseIndex] : null;

    // Parse the problem position and Stockfish best move. Wrapped in try/catch
    // because FEN or annotation data may occasionally be malformed.
    Position? problemPosition;
    Move? bestMove;
    try {
      problemPosition = Chess.fromSetup(Setup.parseFen(fen));
      bestMove = chess_utils.parseBestMove(gameMove, fen);
    } catch (_) {}

    return BlunderTrainerBoardState(
      game: gameMove.game!,
      gameMove: gameMove,
      browseFen: fen,
      browseIndex: browseIndex,
      focusIndex: focusIndex,
      moves: allMoves,
      browseLastMove: browseLastMove,
      // Phase starts at puzzle — the user must find the blunder.
      phase: BlunderTrainerScreenPhase.puzzle,
      blunderMove: chess_utils.computeArrow(
        gameMove,
        allMoves,
        initialFen: gameMove.game?.initialFen,
      ),
      bestMove: bestMove,
      problemPosition: problemPosition,
      showAnnotations: false,
    );
  }
  // ── Navigation ────────────────────────────────────────────────────────────

  @override
  void goTo(int newIndex) {
    state = NavigationLogic.goTo(state, newIndex) as BlunderTrainerBoardState;
  }

  /// Transitions directly to [BlunderTrainerScreenPhase.solved] — called by
  /// `BlunderTrainerNotifier.answer` once the user has submitted their
  /// yes/no answer, unlocking free navigation and exploration.
  void unlockNavigator() {
    state = state.copyWith(
      phase: BlunderTrainerScreenPhase.solved,
      navigatorLocked: false,
      showAnnotations: true,
    );
  }

  // ── Move handling ────────────────────────────────────────────────────────

  @override
  bool onUserMove(NormalMove move) {
    state =
        NavigationLogic.tryApplyMove(state: state, move: move)
            as BlunderTrainerBoardState;

    return true;
  }

  // ── ExplorationBoardController ──────────────────────────────────────────

  @override
  BoardWidgetParams buildBoardWidgetParams() => BoardWidgetParams(
    fen: state.browseFen,
    interactive: state.phase == BlunderTrainerScreenPhase.puzzle ? false : true,
    lastMove: state.browseLastMove,
    showAnnotations: state.showAnnotations,
  );
}
