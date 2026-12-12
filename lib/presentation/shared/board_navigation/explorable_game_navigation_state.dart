import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/presentation/shared/board_navigation/game_navigation_state.dart';
import 'branch_state.dart'; // antes exploration_state.dart

/// See the board state architecture overview in [GameNavigationState] for how this
/// class fits into the Screen → Notifier → State hierarchy shared by every
/// board screen.
///
/// This abstract class extends [GameNavigationState] adding support for free
/// exploration (a user‑created branch). Concrete states that support this
/// feature extend this class instead of [GameNavigationState] directly.
class ExplorableGameNavigationState extends GameNavigationState {
  /// The state of the user‑created branch, if any.
  ///
  /// Use [branchState.isActive] to check whether the user has already started
  /// exploring.
  final BranchState branchState;

  const ExplorableGameNavigationState({
    required super.browseFen,
    required super.browseIndex,
    required super.focusIndex,
    required super.game,
    required super.moves,

    super.showAnnotations,
    super.navigatorLocked,
    super.browseLastMove,
    required this.branchState,
  });

  // 🔑 Factory constructor fromBase
  factory ExplorableGameNavigationState.fromGameNavigationState({
    required GameNavigationState base,
    required BranchState branchState,
  }) {
    return ExplorableGameNavigationState(
      browseFen: base.browseFen,
      browseIndex: base.browseIndex,
      focusIndex: base.focusIndex,
      game: base.game,
      moves: base.moves,
      navigatorLocked: base.navigatorLocked,
      browseLastMove: base.browseLastMove,
      showAnnotations: base.showAnnotations,
      branchState: branchState,
    );
  }

  /// `true` while the screen is in free‑exploration mode.

  bool get isExploring => branchState.isActive;

  /// The move list the navigator should display.
  ///
  /// Returns [branchState.branchMoves] during exploration so the navigator reflects
  /// the branch, and [moves] (the full game line) otherwise.
  @override
  List<GameMove> get navigatorMoves =>
      isExploring ? branchState.branchMoves : moves;

  /// The index at which the current exploration branch diverged from the
  /// main game line, or `null` when not exploring.
  ///
  /// Delegates to [branchState.branchIndex]. Shared navigation UI uses this
  /// to tell original-line chips apart from freely-played branch chips.

  int? get branchDivergenceIndex => branchState.branchIndex;

  @override
  ExplorableGameNavigationState copyWith({
    String? browseFen,
    int? browseIndex,
    int? focusIndex,
    Game? game,
    List<GameMove>? moves,
    bool? navigatorLocked,
    GameMove? browseLastMove,
    BranchState? branchState,
    bool clearExploration = false,
    bool? showAnnotations,
  }) {
    return ExplorableGameNavigationState(
      browseFen: browseFen ?? this.browseFen,
      browseIndex: browseIndex ?? this.browseIndex,
      focusIndex: focusIndex ?? this.focusIndex,
      game: game ?? this.game,
      moves: moves ?? this.moves,
      navigatorLocked: navigatorLocked ?? this.navigatorLocked,
      browseLastMove: browseLastMove ?? this.browseLastMove,

      branchState: clearExploration
          ? const BranchState()
          : branchState ?? this.branchState,
      showAnnotations: showAnnotations ?? this.showAnnotations,
    );
  }

  /// Copy with base properties from a [GameNavigationState].
  ///
  /// Updates all inherited fields from [baseState] while keeping the current
  /// [branchState] unless explicitly overridden.
  ExplorableGameNavigationState copyWithBase({
    required GameNavigationState baseState,
    BranchState? branchState,
    bool clearExploration = false,
  }) {
    return ExplorableGameNavigationState(
      browseFen: baseState.browseFen,
      browseIndex: baseState.browseIndex,
      focusIndex: baseState.focusIndex,
      game: baseState.game,
      moves: baseState.moves,
      navigatorLocked: baseState.navigatorLocked,
      browseLastMove: baseState.browseLastMove,
      showAnnotations: baseState.showAnnotations,

      branchState: clearExploration
          ? const BranchState()
          : branchState ?? this.branchState,
    );
  }
}
