import 'package:chess_prove/domain/entities/game.dart';

import '../../../../domain/entities/game_move.dart';

/// Base navigation state shared by all board features.
///
/// Tracks which position is currently shown on the board while the user
/// browses through the game. Each feature extends this with its own
/// additional fields (e.g. move result, session index) and defines its own
/// complete `copyWith` that includes these inherited fields alongside its
/// own — there is deliberately no `copyWith` here on [GameNavigationState] itself.
/// Every concrete subclass constructs itself directly in its `copyWith`
/// (never via `super.copyWith`), so a shared `copyWith` on this class would
/// only exist to be overridden, and Dart requires an overriding method's
/// named parameters to be a superset of the ones it overrides — which would
/// force every subclass to keep using the exact names `browseFen` / `moves`
/// for its own `copyWith`, even where a more feature-appropriate name (e.g.
/// `fen` / `history`) reads better everywhere else in that feature.
class GameNavigationState {
  /// FEN of the position currently displayed on the board.
  final String browseFen;

  /// Index of the last move played to reach [browseFen] in [moves].
  /// -1 means the game start (before any move).
  final int browseIndex;

  /// Index in [moves] that is the focal point of this board session —
  /// e.g. the blunder move, or the opening divergence. The board starts
  /// one step before this: browseIndex = focusIndex - 1.
  final int focusIndex;

  final Game? game;

  /// The dartchess Move that was last played to reach [browseFen].
  /// Used to highlight origin/destination squares on the board.
  /// and to draw the annotations
  final GameMove? browseLastMove;

  /// All moves of the game, used for navigation.
  final List<GameMove> moves;

  final bool showAnnotations;

  // Free navigation is restricted, the user can only go up to focusIndex
  final bool navigatorLocked;
  const GameNavigationState({
    required this.browseFen,
    required this.browseIndex,
    required this.focusIndex,
    this.game,
    required this.moves,

    this.browseLastMove,
    this.navigatorLocked = false,
    this.showAnnotations = true,
  });

  /// FEN the game started from; null for standard games.
  String? get initialFen => game?.initialFen;

  /// True when the board is showing the focus position (the puzzle/problem).
  bool get atFocusPosition => browseIndex == focusIndex - 1;

  /// The move list that navigation UI (e.g. [BoardNavigatorBar]) should
  /// display.
  ///
  /// Defaults to the full game line [moves]. States that support free
  /// exploration (see [ExplorableGameNavigationState]) override this to
  /// return the synthetic branch move list while exploring, so shared
  /// navigation widgets never need to know whether exploration is supported
  /// by the concrete state they were given.
  List<GameMove> get navigatorMoves => moves;

  /// The highest [GameNavigationState.browseIndex] the user is allowed to
  /// navigate to, or `null` for no restriction.
  ///
  /// Used by features that hide the continuation of a game until the user
  /// has attempted a puzzle (e.g. the Blunder Trainer during its puzzle
  /// phase). When set, chips and transport buttons beyond this index are
  /// neither rendered as reachable nor enabled. This is independent from
  /// the "return to target" button, which remains a distinct action even
  /// when it happens to lead to the same position as the last visible chip.
  int? get navigatorLockedUpperBound => navigatorLocked ? focusIndex - 1 : null;

  GameMove? get currentGameMove =>
      browseIndex == -1 ? null : navigatorMoves[browseIndex];
  GameNavigationState copyWith({
    String? browseFen,
    int? browseIndex,
    int? focusIndex,
    Game? game,
    List<GameMove>? moves,
    GameMove? browseLastMove,
    bool? navigatorLocked,
  }) {
    return GameNavigationState(
      browseFen: browseFen ?? this.browseFen,
      browseIndex: browseIndex ?? this.browseIndex,
      focusIndex: focusIndex ?? this.focusIndex,
      moves: moves ?? this.moves,
      game: game ?? this.game,
      browseLastMove: browseLastMove ?? this.browseLastMove,
      navigatorLocked: navigatorLocked ?? this.navigatorLocked,
    );
  }
}
