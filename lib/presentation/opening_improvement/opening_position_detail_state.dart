// presentation/opening_improvement/opening_position_detail_state.dart

import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/presentation/shared/board_navigation/game_navigation_state.dart';
import 'package:chess_prove/presentation/shared/board_navigation/explorable_game_navigation_state.dart';

import 'package:chess_prove/presentation/shared/board_navigation/branch_state.dart';

enum OpeningPositionDetailStatus { loading, ready, error }

/// Screen phase for the opening position detail screen.
///
/// | Phase      | Board interactive? | Stats source          |
/// |------------|--------------------|-----------------------|
/// | browsing   | No (read-only)     | getLocalByFen (cache) |
/// | exploring  | Yes (both colors) | getStats (cache + API)|
///
/// This is a derived view of [OpeningPositionDetailState.exploration], not
/// an independent field — see [OpeningPositionDetailState.phase].
enum OpeningDetailPhase { browsing, exploring }

/// Immutable state for the opening position detail screen.
///
/// Built on top of the shared board-navigation base: [GameNavigationState] tracks
/// which position is on the board while browsing a fixed game line, and the
/// [ExplorableGameNavigationState]  adds the free-exploration branch that lets
/// the user deviate from that line and play moves for either color.
///
/// ## Index model
///
/// This screen reviews one specific move the user played in a real game
/// (`move.playedSan` at `move.fenBefore`, from the [OpeningImprovementMove]
/// the notifier was created with). That move is the *focus* of the session:
///
/// - [focusIndex] (inherited from [GameNavigationState]) = the index of that played
///   move inside [moves].
/// - [targetMoveIndex] = `focusIndex - 1` = the index such that
///   `fenAfterIndex(targetMoveIndex, moves) == move.fenBefore`. Exposed as a
///   convenience getter using the same name the rest of the screen already
///   uses to refer to "the position being reviewed".
/// - [browseIndex] (inherited) = index of the last move applied to reach
///   [browseFen]. `-1` means the initial position.
/// - [atTarget] is `true` when `browseIndex == targetMoveIndex`, i.e. the
///   board is showing exactly the position before the reviewed move — this
///   is an alias of [atFocusPosition] from [GameNavigationState].
///
/// ## Exploration branch
///
/// While [isActive] is `true` (i.e. [branchState].isActive), the
/// original [moves] list is left untouched and the move navigator instead
/// shows [navigatorMoves], a synthetic branch that starts as a copy of
/// [moves] up to the divergence point and continues with whatever the user
/// plays freely. [branchState] is the single source of truth for this
/// branch — see [BranchState] and  [ExplorationLogic] for the mechanics
/// shared with other board screens (e.g. blunder review). Any move reaching
/// this branch is already fully resolved: chessground handles promotion
/// selection internally before ever notifying the notifier, so there is no
/// pending-promotion field on this state.
///
/// ## Stats
///
/// Both arrows and the stats table are shown whenever [openingStats] is
/// non-empty, regardless of whether [atTarget] is true.
class OpeningPositionDetailState extends ExplorableGameNavigationState {
  // ── Load status ───────────────────────────────────────────────────────
  final OpeningPositionDetailStatus status;
  final String? errorMessage;

  // ── Available games ───────────────────────────────────────────────────
  final List<Game> availableGames;
  final int currentGameIndex;

  // ── Opening stats ─────────────────────────────────────────────────────

  /// Stats for the current [browseFen]. Empty while loading or when no
  /// data exists for this position.
  final List<OpeningMoveStat> openingStats;

  // ── Constructor ───────────────────────────────────────────────────────

  const OpeningPositionDetailState({
    this.status = OpeningPositionDetailStatus.loading,
    this.errorMessage,
    this.availableGames = const [],
    this.currentGameIndex = 0,
    super.game,
    super.moves = const [],
    super.browseIndex = -1,
    super.browseFen = '',
    super.focusIndex = 0,
    super.browseLastMove,
    super.navigatorLocked,
    super.showAnnotations,
    this.openingStats = const [],
    super.branchState = const BranchState(),
  });

  // ── Derived getters ───────────────────────────────────────────────────

  /// True when the board is showing the position immediately before the
  /// reviewed move (`move.fenBefore`). Alias of [atFocusPosition] kept
  /// under the name this screen's notifier and widgets already use.
  bool get atTarget => atFocusPosition;

  /// Index such that `fenAfterIndex(targetMoveIndex, moves) ==
  /// move.fenBefore`. Derived from [focusIndex], which holds the index of
  /// the reviewed move itself.
  int get targetMoveIndex => focusIndex - 1;

  /// True when there is opening data to show (arrows + table).
  bool get hasStats => openingStats.isNotEmpty;

  /// Current interaction phase, derived from [exploration] so there is a
  /// single source of truth (a screen can't be "browsing" while
  /// [exploration] holds an active branch, or vice versa). Kept for any
  /// code that prefers switching on a phase enum over reading [isExploring]
  /// directly.
  OpeningDetailPhase get phase =>
      isExploring ? OpeningDetailPhase.exploring : OpeningDetailPhase.browsing;

  bool get hasPreviousGame => currentGameIndex > 0;
  bool get hasNextGame => currentGameIndex < availableGames.length - 1;

  /// Whether it is white's turn in [browseFen].
  bool get isWhiteTurnAtBrowse {
    if (browseFen.isEmpty) return true;
    final parts = browseFen.split(' ');
    return parts.length > 1 && parts[1] == 'w';
  }

  /// SAN of the next move in the game line from the current browse position.
  String? get playedSanAtBrowse {
    final nextIndex = browseIndex + 1;
    if (nextIndex >= moves.length) return null;
    return moves[nextIndex].san;
  }

  /// UCI of the move actually played in the game from the current browse
  /// position, resolved by matching [playedSanAtBrowse] against
  /// [openingStats].
  ///
  /// Used to highlight the game move as a blue arrow when browsing.
  /// Returns null while exploring (there is no "game move" concept once the
  /// user has branched off) or when no matching stat exists.
  String? get playedUciAtBrowse {
    if (isExploring) return null;
    final nextIndex = browseIndex + 1;
    if (nextIndex >= moves.length) return null;
    final playedSan = moves[nextIndex].san;
    for (final stat in openingStats) {
      if (stat.moveSan == playedSan) return stat.moveUci;
    }
    return null;
  }

  Game? get currentGame =>
      availableGames.isEmpty ? null : availableGames[currentGameIndex];
  /*
  // ── ExplorableBoardState ─────────────────────────────────────────────

  /// The position used to validate moves and derive [activePosition] when
  /// not exploring: simply [browseFen] parsed into a [Position]. Returns
  /// null if [browseFen] is empty or malformed (e.g. before the initial
  /// load has completed).
  @override
  Position? getOriginalPosition() {
    if (browseFen.isEmpty) return null;
    try {
      return Chess.fromSetup(Setup.parseFen(browseFen));
    } catch (_) {
      return null;
    }
  }
*/
  // ── copyWith ──────────────────────────────────────────────────────────

  @override
  OpeningPositionDetailState copyWith({
    // BoardState fields
    String? browseFen,
    int? browseIndex,
    int? focusIndex,
    List<GameMove>? moves,
    Game? game,
    GameMove? browseLastMove,
    bool clearBrowseLastMove = false,
    bool? navigatorLocked,
    // Load status
    OpeningPositionDetailStatus? status,
    String? errorMessage,
    // Available games
    List<Game>? availableGames,
    int? currentGameIndex,
    // Opening stats
    List<OpeningMoveStat>? openingStats,
    // Exploration
    BranchState? branchState,
    bool clearExploration = false,
    bool? showAnnotations,
  }) {
    return OpeningPositionDetailState(
      // BoardState
      browseFen: browseFen ?? this.browseFen,
      browseIndex: browseIndex ?? this.browseIndex,
      focusIndex: focusIndex ?? this.focusIndex,
      game: game ?? this.game,
      moves: moves ?? this.moves,
      browseLastMove: clearBrowseLastMove
          ? null
          : (browseLastMove ?? this.browseLastMove),
      navigatorLocked: navigatorLocked ?? this.navigatorLocked,
      // Load status
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      // Available games
      availableGames: availableGames ?? this.availableGames,
      currentGameIndex: currentGameIndex ?? this.currentGameIndex,
      // Opening stats
      openingStats: openingStats ?? this.openingStats,
      // Exploration
      branchState: clearExploration
          ? const BranchState()
          : (branchState ?? this.branchState),
      showAnnotations: showAnnotations ?? this.showAnnotations,
    );
  }
}
