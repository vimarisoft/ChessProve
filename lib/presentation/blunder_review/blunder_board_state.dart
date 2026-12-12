import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/presentation/shared/board_navigation/explorable_game_navigation_state.dart';
import 'package:chess_prove/presentation/shared/board_navigation/branch_state.dart';

import '../../../domain/entities/game_move.dart';

// ── Board state for blunder review / training ────────────────────────────────

/// Immutable state driving a blunder board, shared by the blunder-review and
/// blunder-trainer screens.
///
/// Extends [ExplorableGameNavigationState] (which owns [browseFen], [browseIndex], [focusIndex],
/// [moves] and [browseLastMove]) and adds all blunder-specific fields.
///
/// ### Exploration branch
/// When the user enters [BlunderScreenPhase.exploration] the original
/// [moves] list (the full game line) is preserved unchanged. A parallel
/// branch is tracked in [branchState] (see [BranchState]). Discarding the
/// branch restores navigation along the original game line.
///

class BlunderBoardState extends ExplorableGameNavigationState {
  // ── Source move ─────────────────────────────────────────────────────────────

  /// The blunder move this board is reviewing or training, enriched with
  /// full annotation data (and, when available, its parent [Game] attached).
  /// Presentation widgets always read the move from here rather than
  /// threading a separately-loaded copy through their own constructors, so
  /// there is only ever one source of truth for "which move is this board
  /// about".
  final GameMove gameMove;

  // ── Puzzle fields ───────────────────────────────────────────────────────────

  /// The actual blunder move from the game (shown as a red arrow when solved).
  final Move? blunderMove;

  /// Stockfish's best reply at the problem position (green arrow when solved).
  final Move? bestMove;

  /// The chess [Position] at the problem moment — used to validate user moves.
  final Position? problemPosition;

  // ── Constructor ─────────────────────────────────────────────────────────────

  const BlunderBoardState({
    ///Original GameMove used to create the notifier.  Stored here to be able to ref.read the notifier without creating a new
    ///one with gameMoveWithGame
    required this.gameMove,

    // BoardState
    required super.game,
    required super.browseFen,
    required super.browseIndex,
    required super.focusIndex,
    required super.moves,
    super.showAnnotations,
    super.browseLastMove,
    super.navigatorLocked = false,

    this.blunderMove,
    this.bestMove,
    this.problemPosition,

    // Exploration
    super.branchState = const BranchState(),
  });

  // ── Convenience getters ─────────────────────────────────────────────────────

  /// `true` when the board is showing the problem's focus position
  /// (i.e. [browseIndex] == [focusIndex] − 1).
  bool get atProblem => atFocusPosition;

  // ── copyWith ────────────────────────────────────────────────────────────────

  @override
  BlunderBoardState copyWith({
    Game? game,
    GameMove? gameMove,

    // BoardState fields
    String? browseFen,
    int? browseIndex,
    int? focusIndex,
    List<GameMove>? moves,
    GameMove? browseLastMove,
    bool clearBrowseLastMove = false,
    // Puzzle fields

    Move? lastUserMove,
    bool clearLastUserMove = false,
    Move? blunderMove,
    Move? bestMove,
    Position? problemPosition,
    bool? navigatorLocked,
    // Exploration
    BranchState? branchState,
    bool clearExploration = false,
    bool? showAnnotations,
  }) {
    return BlunderBoardState(
      game: game ?? this.game,
      gameMove: gameMove ?? this.gameMove,

      // BoardState
      browseFen: browseFen ?? this.browseFen,
      browseIndex: browseIndex ?? this.browseIndex,
      focusIndex: focusIndex ?? this.focusIndex,
      moves: moves ?? this.moves,
      browseLastMove: clearBrowseLastMove
          ? null
          : (browseLastMove ?? this.browseLastMove),

      blunderMove: blunderMove ?? this.blunderMove,
      bestMove: bestMove ?? this.bestMove,
      problemPosition: problemPosition ?? this.problemPosition,
      // Once unlocked, never lock again — ratchet flag.
      navigatorLocked: this.navigatorLocked ? (navigatorLocked ?? true) : false,
      // Exploration
      branchState: clearExploration
          ? const BranchState()
          : branchState ?? this.branchState,
      showAnnotations: showAnnotations ?? this.showAnnotations,
    );
  }
}
