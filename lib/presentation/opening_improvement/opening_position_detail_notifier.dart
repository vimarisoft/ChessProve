// presentation/opening_improvement/opening_position_detail_notifier.dart

import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/domain/entities/game.dart';

import 'package:chess_prove/domain/entities/opening_improvement_move.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_position_detail_state.dart';
import 'package:chess_prove/presentation/shared/board/board_widget_params.dart';

import 'package:chess_prove/presentation/shared/board_navigation/board_with_navigator_controller.dart';

import 'package:chess_prove/presentation/shared/board_navigation/navigation_logic.dart';
import 'package:chess_prove/presentation/shared/l10n.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part "opening_position_detail_notifier.g.dart";

/// Manages state for the opening position detail screen.
///
/// ## Index model
///
/// This screen reviews one specific move the user played in a real game.
/// [OpeningPositionDetailState.focusIndex] holds the index of that played
/// move inside `moves`; [OpeningPositionDetailState.targetMoveIndex]
/// (`focusIndex - 1`) is the position immediately before it — the position
/// the whole screen is centred on.
///
/// [browseIndex] = index of the last move applied to reach [browseFen]:
///   -1  → initial position
///    N  → position after moves[N]
///
/// ## Interactive board & implicit exploration
///
/// The chess board is **always interactive**. Both colors can move freely
/// from any position. When the user plays a legal move:
/// - If the board is browsing the fixed game line, it automatically enters
///   exploration mode and creates a synthetic branch starting from the
///   current position.
/// - If already exploring, the move is appended to the existing branch.
///
/// This mirrors the behavior of `BlunderBoardScreen`: no explicit "explore"
/// button is needed — just start moving pieces. Both screens share the same
/// underlying mechanics via `ExplorationLogic` and the `ExplorableBoardState`
/// mixin (see `opening_position_detail_state.dart`), and both implement
/// [ExplorationBoardController] so the presentation layer can render their
/// board and route moves identically.
///
/// ### Navigation during exploration
///
/// While exploring, the move navigator shows the synthetic branch
/// (`state.navigatorMoves`). The user can move back and forth within the
/// branch. Navigating back past the branch point (the position where the
/// divergence started) automatically exits exploration and returns to
/// browsing the original game line.
///
/// The central "⊙" button (goToTarget) also exits exploration and returns
/// to the target position (the position before the user's played move).
///
/// ### Stats loading
///
/// - **Browsing mode**: stats are loaded from the local cache only
///   (`getLocalByFen`), which is fast and sufficient for the user's own games.
/// - **Exploration mode**: stats are loaded with `getStats`, which falls back
///   to the Lichess API. This ensures the user sees opening data even for
///   positions that were never in their games.
@riverpod
class OpeningPositionDetailNotifier extends _$OpeningPositionDetailNotifier
    implements BoardWithNavigatorController {
  late final OpeningImprovementMove _move;

  @override
  OpeningPositionDetailState build(OpeningImprovementMove move) {
    _move = move;
    Future.microtask(() => _init());
    return const OpeningPositionDetailState();
  }

  // ── Init ──────────────────────────────────────────────────────────────

  Future<void> _init() async {
    try {
      final repo = ref.read(databaseRepositoryProvider);

      final results = await Future.wait([
        repo.getGamesContainingFen(_move.fenBefore),
        repo.getLocalByFen(_move.fenBefore),
      ]);

      final games = results[0] as List<Game>;
      final stats = results[1] as List<OpeningMoveStat>;

      if (games.isEmpty) {
        state = state.copyWith(
          status: OpeningPositionDetailStatus.error,
          errorMessage: currentL10n().noGamesForPosition,
        );
        return;
      }

      await _loadGame(games: games, stats: stats, index: 0);
    } catch (e) {
      state = state.copyWith(
        status: OpeningPositionDetailStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> _loadGame({
    required List<Game> games,
    required List<OpeningMoveStat> stats,
    required int index,
  }) async {
    final repo = ref.read(databaseRepositoryProvider);
    final moves = await repo.getGameMoves(games[index].id);

    // Find the played move (e.g. Re8) in the move list.
    final playedMoveIndex = moves.indexWhere(
      (m) => m.fenBefore == _move.fenBefore && m.san == _move.playedSan,
    );

    // focusIndex = the index of the reviewed move itself. Falls back to 0
    // (rather than -1) when the move isn't found or is the very first move
    // of the game, so that `targetMoveIndex` (focusIndex - 1) still resolves
    // to -1, matching the "initial position" convention used everywhere
    // else in this state.
    final focusIndex = playedMoveIndex > 0 ? playedMoveIndex : 0;
    final targetMoveIndex = focusIndex - 1;

    // browseLastMove = the move that led TO the target position.
    final browseLastMove = targetMoveIndex >= 0 ? moves[targetMoveIndex] : null;

    state = state.copyWith(
      status: OpeningPositionDetailStatus.ready,
      availableGames: games,
      currentGameIndex: index,
      moves: moves,
      focusIndex: focusIndex,
      browseIndex: targetMoveIndex,
      browseFen: _move.fenBefore,
      browseLastMove: browseLastMove,
      clearBrowseLastMove: browseLastMove == null,
      openingStats: stats,
      // Reset exploration on game switch.
      clearExploration: true,
    );
  }

  // ── Browse navigation ─────────────────────────────────────────────────

  /// Navigates to the position after moves[newIndex].
  ///
  /// If currently exploring and newIndex ≤ the branch's divergence point,
  /// exits exploration and returns to browsing the original line at that
  /// index instead.
  @override
  void goTo(int newIndex) {
    final newState =
        NavigationLogic.goTo(state, newIndex) as OpeningPositionDetailState;
    state = newState.copyWith(openingStats: []);

    _loadLocalStatsForFen(state.browseFen);
    return;
  }

  bool get isExploringState => state.isExploring;

  // ── Game switching ────────────────────────────────────────────────────

  Future<void> switchToGame(int index) async {
    if (index < 0 || index >= state.availableGames.length) return;
    await _loadGame(
      games: state.availableGames,
      stats: state.openingStats,
      index: index,
    );
  }

  void nextGame() => switchToGame(state.currentGameIndex + 1);
  void previousGame() => switchToGame(state.currentGameIndex - 1);

  // ── Exploration — move handling ───────────────────────────────────────

  /// Handles a legal move played by the user on the board.
  ///
  /// Always enters / stays in exploration mode. [move] is always fully
  /// resolved — chessground shows its own promotion picker internally and
  /// only calls back once the choice is made. Delegates validation and
  /// branch bookkeeping to `ExplorationLogic.tryApplyMove`, which is shared
  /// with every other board screen that supports free exploration.
  ///
  /// Returns `true` when the move has been finalized (board should update),
  /// `false` when the move was illegal.
  @override
  bool onUserMove(NormalMove move) {
    final newState =
        NavigationLogic.tryApplyMove(state: state, move: move)
            as OpeningPositionDetailState;
    state = newState.copyWith(openingStats: []);

    _loadStatsForFen(state.browseFen);
    return true;
  }

  /// Discards the exploration branch and returns to browsing mode at the
  /// branch point.
  void exitExploration() {
    final newState =
        NavigationLogic.exitExploration(state) as OpeningPositionDetailState;
    state = newState.copyWith(openingStats: []);

    _loadStatsForFen(state.browseFen);
  }

  // ── ExplorationBoardController ──────────────────────────────────────────

  /// What the board should currently display and whether it accepts input —
  /// the single hand-off point `ChessBoardWidget` uses to render this
  /// screen's board.
  ///
  /// The board is **always interactive** regardless of the phase: if the
  /// user plays a move while browsing, [onExplorationMove] will
  /// automatically enter exploration mode. `state.browseFen` already
  /// reflects whichever position should currently be shown — browsed game
  /// line or exploration branch alike — so this just wraps it together with
  /// the last-move highlight.
  @override
  BoardWidgetParams buildBoardWidgetParams() => BoardWidgetParams(
    fen: state.browseFen,
    interactive: true,
    lastMove: state.browseLastMove,
  );

  /// Loads opening stats for [fen].
  ///
  /// The guard `state.browseFen == fen` prevents stale results from
  /// overwriting state when the user navigates quickly.
  Future<void> _loadStatsForFen(String fen) async {
    final repo = ref.read(databaseRepositoryProvider);
    final stats = await repo.getStats(fen: fen);

    if (state.browseFen == fen) {
      state = state.copyWith(openingStats: stats);
    }
  }

  /// Loads opening stats for [fen] only from database (to use while not exploring)
  /// no need to call the api, as the real game moves has been already looked up
  ///
  /// The guard `state.browseFen == fen` prevents stale results from
  /// overwriting state when the user navigates quickly.
  Future<void> _loadLocalStatsForFen(String fen) async {
    final repo = ref.read(databaseRepositoryProvider);
    final stats = await repo.getLocalByFen(fen);

    if (state.browseFen == fen) {
      state = state.copyWith(openingStats: stats);
    }
  }
}
