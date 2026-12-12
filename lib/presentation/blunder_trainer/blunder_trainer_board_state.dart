import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/presentation/shared/board_navigation/explorable_game_navigation_state.dart';
import 'package:chess_prove/presentation/shared/board_navigation/branch_state.dart';

import '../../../domain/entities/game_move.dart';

// ── Screen phase ──────────────────────────────────────────────────────────────

/// Drives which UI layer is active in both the blunder-review and
/// blunder-trainer board screens.
///
/// The phase transitions follow a one-way graph (with one allowed back-edge):
///
/// ```
///  puzzle  ──► solved
///    ▲              │
///    └── (retry) ───┘
///
///
/// • [puzzle]        – Board locked on the problem position. User must answer.
/// • [solved]        – Navigator unlocked; solution arrows shown. User can
///                     navigate the game or enter exploration by moving freely.

enum BlunderTrainerScreenPhase { puzzle, solved }

// ── Board state for blunder review / training ────────────────────────────────

/// Immutable state driving a blunder board, shared by the blunder-review and
/// blunder-trainer screens.
///
/// Extends [ExplorableGameNavigationState] (which owns [browseFen], [browseIndex], [focusIndex],
/// [moves] and [browseLastMove]) and adds all blunder-specific fields.
///

class BlunderTrainerBoardState extends ExplorableGameNavigationState {
  // ── Source move ─────────────────────────────────────────────────────────────

  /// The blunder move this board is reviewing or training, enriched with
  /// full annotation data (and, when available, its parent [Game] attached).
  /// Presentation widgets always read the move from here rather than
  /// threading a separately-loaded copy through their own constructors, so
  /// there is only ever one source of truth for "which move is this board
  /// about".
  final GameMove gameMove;

  // ── Puzzle fields ───────────────────────────────────────────────────────────

  /// Current phase of the screen — drives UI and move-handling logic.
  final BlunderTrainerScreenPhase phase;

  /// The move the user played (shown as a highlight on the board).
  final Move? lastUserMove;

  /// The actual blunder move from the game (shown as a red arrow when solved).
  final Move? blunderMove;

  /// Stockfish's best reply at the problem position (green arrow when solved).
  final Move? bestMove;

  /// The chess [Position] at the problem moment — used to validate user moves.
  final Position? problemPosition;

  // ── Constructor ─────────────────────────────────────────────────────────────

  const BlunderTrainerBoardState({
    required this.gameMove,
    // BoardState fields
    required super.game,
    required super.browseFen,
    required super.browseIndex,
    required super.focusIndex,
    required super.moves,
    super.browseLastMove,
    super.navigatorLocked = true,
    super.showAnnotations,

    // Puzzle fields
    this.phase = BlunderTrainerScreenPhase.puzzle,

    this.lastUserMove,
    this.blunderMove,
    this.bestMove,
    this.problemPosition,

    // Exploration
    super.branchState = const BranchState(),
  });

  // ── copyWith ────────────────────────────────────────────────────────────────
  @override
  BlunderTrainerBoardState copyWith({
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
    BlunderTrainerScreenPhase? phase,

    Move? blunderMove,
    Move? bestMove,
    Position? problemPosition,
    bool? navigatorLocked,
    // Exploration
    BranchState? branchState,
    bool clearExploration = false,
    bool? showAnnotations,
  }) {
    return BlunderTrainerBoardState(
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
      // Puzzle
      phase: phase ?? this.phase,

      blunderMove: blunderMove ?? this.blunderMove,
      bestMove: bestMove ?? this.bestMove,
      problemPosition: problemPosition ?? this.problemPosition,
      // Once unlocked, never lock again — ratchet flag.
      navigatorLocked: this.navigatorLocked ? (navigatorLocked ?? true) : false,
      // Exploration
      branchState: clearExploration
          ? const BranchState()
          : (branchState ?? this.branchState),
      showAnnotations: showAnnotations ?? this.showAnnotations,
    );
  }
}
