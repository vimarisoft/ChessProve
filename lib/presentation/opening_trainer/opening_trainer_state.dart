import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/domain/entities/game.dart';

import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/domain/entities/opening_position_annotation.dart';
import 'package:chess_prove/presentation/shared/board_navigation/game_navigation_state.dart';

enum OpeningTrainerStatus {
  /// Initial screen — user picks white or black.
  pickingSide,

  /// Fetching stats from local DB / Lichess API for the live position.
  loadingStats,

  /// Live position, player's turn. Board is interactive.
  /// No stats shown — showing them would reveal the best move.
  /// "Your turn" message is displayed.
  waitingForPlayerMove,

  /// Live position, just after the player moved.
  /// Feedback banner + stats table + arrow shapes are shown.
  showingFeedback,

  /// Opponent is about to play automatically (brief pause).
  opponentThinking,

  /// User is navigating backwards through history.
  /// Board is interactive (exploration). Local stats + arrows shown if available.
  /// No banner, no "Your turn" message.
  browsingHistory,

  /// Lichess has no data for this position — end of opening tree.
  noStats,

  /// Unexpected error.
  error,
}

/// Immutable state for the opening trainer screen.
///
/// Extends [GameNavigationState] for its navigation model: [GameNavigationState.browseFen] is
/// the FEN currently rendered (exposed here under the more familiar name
/// [fen] via a thin getter/setter-style constructor parameter),
/// [GameNavigationState.moves] is the ordered list of moves played so far (player and
/// opponent alternating, exposed as [history]), and [GameNavigationState.browseIndex]
/// is which entry is currently displayed (`-1` = initial position).
/// [GameNavigationState.focusIndex] is always kept equal to `moves.length` by the
/// constructor below, so [GameNavigationState.atFocusPosition] (aliased here as
/// [atLive]) is true exactly when the board shows the most recently played
/// position. This screen has no free-exploration branch — moves are
/// constrained to whatever the opening database offers, never played
/// freely — so it does not apply the `ExplorableBoardState` mixin.
class OpeningTrainerState extends GameNavigationState {
  final OpeningTrainerStatus status;
  final Side? playerSide;

  /// FEN of the live (furthest) position reached in the session. Distinct
  /// from [fen] (the position currently displayed while browsing
  /// backwards).
  final String liveFen;

  /// The status at the live position — restored when navigating back to live.
  final OpeningTrainerStatus liveStatus;

  /// Stats for the current position.
  /// - In [showingFeedback]: live stats (used for banner + arrows + table).
  /// - In [browsingHistory]: local stats for the browsed position (arrows + table).
  /// - In [waitingForPlayerMove]: always empty.
  final List<OpeningMoveStat> stats;

  /// Snapshot of stats at the live position — restored on return from browse.
  final List<OpeningMoveStat> liveStats;

  final OpeningPositionAnnotation? annotation;
  final String? playedUci;
  final bool? wasCorrect;
  final bool? wasBest;

  final String? errorMessage;

  /// Played opponent move, stored to show some info to the user.
  final OpeningMoveStat? opponentMoveStats;

  static const String _kStartFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  /// Not `const` — [GameNavigationState.focusIndex] is derived from `history.length`
  /// below, so it cannot be a compile-time constant expression in general.
  OpeningTrainerState({
    super.game,
    this.status = OpeningTrainerStatus.pickingSide,
    this.playerSide,
    super.browseFen = _kStartFen,
    this.liveFen = _kStartFen,
    this.liveStatus = OpeningTrainerStatus.waitingForPlayerMove,
    super.moves = const [],
    super.browseIndex = -1,
    super.browseLastMove,
    super.focusIndex = 0,
    super.navigatorLocked,
    this.stats = const [],
    this.liveStats = const [],
    this.annotation,
    this.playedUci,
    this.wasCorrect,
    this.wasBest,

    this.errorMessage,
    this.opponentMoveStats,
  });

  @override
  OpeningTrainerState copyWith({
    OpeningTrainerStatus? status,
    Game? game,
    Side? playerSide,
    String? browseFen,
    String? liveFen,
    OpeningTrainerStatus? liveStatus,
    List<GameMove>? moves,
    int? browseIndex,
    int? focusIndex,
    bool? navigatorLocked,
    GameMove? browseLastMove,
    bool clearBrowseLastMove = false,
    List<OpeningMoveStat>? stats,
    List<OpeningMoveStat>? liveStats,
    OpeningPositionAnnotation? annotation,
    String? playedUci,
    bool? wasCorrect,
    bool? wasBest,
    String? errorMessage,
    OpeningMoveStat? opponentMoveStats,
    bool clearAnnotation = false,
    bool clearFeedback = false,
    bool clearError = false,
  }) {
    return OpeningTrainerState(
      status: status ?? this.status,
      game: game ?? this.game,
      playerSide: playerSide ?? this.playerSide,
      browseFen: browseFen ?? this.browseFen,
      liveFen: liveFen ?? this.liveFen,
      liveStatus: liveStatus ?? this.liveStatus,
      moves: moves ?? this.moves,
      browseIndex: browseIndex ?? this.browseIndex,
      browseLastMove: clearBrowseLastMove
          ? null
          : (browseLastMove ?? this.browseLastMove),
      focusIndex: focusIndex ?? this.focusIndex,
      navigatorLocked: navigatorLocked ?? this.navigatorLocked,
      stats: stats ?? this.stats,
      liveStats: liveStats ?? this.liveStats,
      annotation: clearAnnotation ? null : (annotation ?? this.annotation),
      playedUci: clearFeedback ? null : (playedUci ?? this.playedUci),
      wasCorrect: clearFeedback ? null : (wasCorrect ?? this.wasCorrect),
      wasBest: clearFeedback ? null : (wasBest ?? this.wasBest),

      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      opponentMoveStats: opponentMoveStats ?? this.opponentMoveStats,
    );
  }

  // ── Convenience getters ───────────────────────────────────────────────────

  /// True when the user is at the live position. Alias of [atFocusPosition]
  /// — see the class-level doc for why the two coincide in this screen.
  bool get atLive => atFocusPosition;

  List<OpeningMoveStat> get sortedStats {
    if (stats.isEmpty || playerSide == null) return stats;
    final isWhite = playerSide == Side.white;
    return [...stats]..sort((a, b) {
      final wA = a.winRateFor(isWhiteTurn: isWhite);
      final wB = b.winRateFor(isWhiteTurn: isWhite);
      final cmp = wB.compareTo(wA);
      return cmp != 0 ? cmp : b.totalGames.compareTo(a.totalGames);
    });
  }

  String? get bestMoveUci => sortedStats.firstOrNull?.moveUci;

  OpeningMoveStat? get playedStat => playedUci == null
      ? null
      : stats.where((s) => s.moveUci == playedUci).firstOrNull;
}
