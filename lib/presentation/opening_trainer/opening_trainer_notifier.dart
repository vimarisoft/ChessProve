import 'dart:math';

import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/domain/entities/opening_move_stat_extensions.dart';
import 'package:chess_prove/presentation/shared/board/board_widget_params.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_with_navigator_controller.dart';
import 'package:chess_prove/presentation/shared/l10n.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'opening_trainer_state.dart';

part 'opening_trainer_notifier.g.dart';

const double kCorrectMoveTolerance = 0.05;
const int kMinPlayedGames = 10;
const int kOpponentTopMoves = 999; //can play every played move
const int kOpponentThinkingMs = 800;
const String _kTrainerGameId = '__ot__';

@riverpod
class OpeningTrainer extends _$OpeningTrainer
    implements BoardWithNavigatorController {
  final Set<String> _recordedFens = {};
  final _rng = Random();

  @override
  OpeningTrainerState build() => OpeningTrainerState();

  // ── Public API ────────────────────────────────────────────────────────────

  Future<void> chooseSide(Side side, _, _) async {
    state = state.copyWith(
      game: Game.synthetic(userIsWhite: side == Side.white),
      playerSide: side,
      clearError: true,
    );
    await _loadStats(state.browseFen);
  }

  /// Called by the board's onMove callback.
  /// Works from any status that allows interaction:
  /// [waitingForPlayerMove], [browsingHistory], [showingFeedback] (opponent turn).
  @override
  bool onUserMove(NormalMove move) {
    final allowedStatuses = {
      OpeningTrainerStatus.waitingForPlayerMove,
      OpeningTrainerStatus.browsingHistory,
      OpeningTrainerStatus.showingFeedback,
    };
    if (!allowedStatuses.contains(state.status)) return false;

    final uci =
        '${move.from.name}${move.to.name}${move.promotion?.letter ?? ''}';
    _applyMove(uci);
    return true;
  }

  void retryMove() {
    if (state.status != OpeningTrainerStatus.showingFeedback) return;
    final previousFen = state.liveStats.firstOrNull?.fen ?? state.liveFen;

    // Rewind: remove the player's last move from history
    final trimmed = state.moves.isEmpty
        ? <GameMove>[]
        : state.moves.sublist(0, state.moves.length - 1);

    // Recompute liveFen as the fen before the player's move
    final rewindFen = trimmed.isEmpty
        ? 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'
        : previousFen;

    state = state.copyWith(
      status: OpeningTrainerStatus.waitingForPlayerMove,
      liveStatus: OpeningTrainerStatus.waitingForPlayerMove,
      browseFen: rewindFen,
      liveFen: rewindFen,
      moves: trimmed,
      browseIndex: trimmed.length - 1,
      focusIndex: trimmed.length,
      stats: [],
      liveStats: [],
      browseLastMove: trimmed.last,
      clearFeedback: true,
      clearError: true,
    );
  }

  Future<void> letOpponentMove() async {
    if (state.status != OpeningTrainerStatus.showingFeedback) return;

    final currentFen = state.browseFen;
    state = state.copyWith(
      status: OpeningTrainerStatus.opponentThinking,
      liveStatus: OpeningTrainerStatus.opponentThinking,
    );

    final opponentStats = await ref
        .read(databaseRepositoryProvider)
        .getStats(fen: currentFen);

    if (opponentStats.isEmpty) {
      state = state.copyWith(
        status: OpeningTrainerStatus.noStats,
        liveStatus: OpeningTrainerStatus.noStats,
      );
      return;
    }

    final opponentMove = _pickOpponentMove(opponentStats);
    if (opponentMove == null) {
      state = state.copyWith(
        status: OpeningTrainerStatus.noStats,
        liveStatus: OpeningTrainerStatus.noStats,
      );
      return;
    }

    await Future.delayed(const Duration(milliseconds: kOpponentThinkingMs));

    final fenAfterOpponent = chess_utils.fenAfterMove(
      currentFen,
      opponentMove.moveUci,
    );
    if (fenAfterOpponent == null) {
      state = state.copyWith(
        status: OpeningTrainerStatus.error,
        liveStatus: OpeningTrainerStatus.error,
        errorMessage: currentL10n().errorApplyingOpponentMove,
      );
      return;
    }

    final opponentGameMove = _buildGameMove(
      san: opponentMove.moveSan,
      uci: opponentMove.moveUci,
      history: state.moves,
    );
    final newHistory = [...state.moves, opponentGameMove];

    state = state.copyWith(
      moves: newHistory,
      browseIndex: newHistory.length - 1,
      focusIndex: newHistory.length,
      opponentMoveStats: opponentMove,
      browseLastMove: newHistory.last,
    );

    await _loadStats(fenAfterOpponent);
  }

  /// Navigate to a position in the history.
  /// -1 = initial position, history.length-1 = live.
  @override
  Future<void> goTo(int index) async {
    final clamped = index.clamp(-1, state.moves.length - 1);
    if (clamped == state.browseIndex) return;

    final isGoingToLive = clamped == state.moves.length - 1;

    if (isGoingToLive) {
      // Restore live state exactly as it was
      state = state.copyWith(
        browseIndex: clamped,
        browseFen: state.liveFen,
        status: state.liveStatus,
        stats: state.liveStats,
        browseLastMove: state.moves[clamped],
      );
      return;
    }

    // Browsing backwards — compute FEN and load local stats
    final newFen = _fenAtIndex(clamped);
    state = state.copyWith(
      browseIndex: clamped,
      browseFen: newFen,
      status: OpeningTrainerStatus.browsingHistory,
      stats: [], // clear while loading
      browseLastMove: state.moves[clamped],
      clearFeedback: true,
    );

    // Load local stats only (no API call while browsing)
    final localStats = await ref
        .read(databaseRepositoryProvider)
        .getLocalByFen(newFen);

    // Guard: user may have navigated again before this completed
    if (state.browseIndex != clamped) return;

    state = state.copyWith(stats: localStats);
  }

  void restart() {
    _recordedFens.clear();
    state = OpeningTrainerState();
  }

  // ── Board rendering ─────────────────────────────────────────────────────

  /// What the board should currently display and whether it accepts input —
  /// the single hand-off point `ChessBoardWidget` uses to render this
  /// screen's board.
  ///
  /// Unlike [BlunderBoardNotifier] or `OpeningPositionDetailNotifier`, this
  /// notifier does not implement `ExplorationBoardController`: moves here
  /// are always constrained to whatever the opening database offers
  /// ([onUserMove]), never played freely, so there is no exploration
  /// branch to route through a shared interface. This method exists purely
  /// as a convenience so the screen builds `BoardWidgetParams` the same way
  /// every other board screen does.
  ///
  /// The board only accepts input in [OpeningTrainerStatus.waitingForPlayerMove],
  /// [OpeningTrainerStatus.browsingHistory] and [OpeningTrainerStatus.showingFeedback]
  /// — the remaining statuses (loading, opponent thinking, no stats, error)
  /// show a frozen board.
  @override
  BoardWidgetParams buildBoardWidgetParams() => BoardWidgetParams(
    fen: state.browseFen,
    interactive: const {
      OpeningTrainerStatus.waitingForPlayerMove,
      OpeningTrainerStatus.browsingHistory,
      OpeningTrainerStatus.showingFeedback,
    }.contains(state.status),
    lastMove: state.browseLastMove,
  );

  // ── Private ───────────────────────────────────────────────────────────────

  /// Applies any move (player or opponent) from the current position.
  /// Detects whose turn it is and handles accordingly.
  Future<void> _applyMove(String uci) async {
    final currentFen = state.browseFen;
    final pos = Chess.fromSetup(Setup.parseFen(currentFen));
    final isOpponentTurn = pos.turn != state.playerSide;

    final newFen = chess_utils.fenAfterMove(currentFen, uci);

    // Build SAN
    final san =
        state.stats.where((s) => s.moveUci == uci).firstOrNull?.moveSan ??
        chess_utils.uciToSan(currentFen, uci) ??
        uci;

    // Truncate history to current browse point then append
    final base = state.moves.sublist(0, state.browseIndex + 1);
    final moveEntry = _buildGameMove(san: san, uci: uci, history: base);
    final newHistory = [...base, moveEntry];

    if (isOpponentTurn) {
      // Manual opponent move — just advance, no feedback, no recording
      state = state.copyWith(
        moves: newHistory,
        browseIndex: newHistory.length - 1,
        focusIndex: newHistory.length,
        stats: [],
        liveStats: [],
        browseLastMove: newHistory.last,
      );
      await _loadStats(newFen ?? currentFen);
      return;
    }

    // Player move — fetch stats now if not already loaded (they are kept
    // empty during waitingForPlayerMove so the best move isn't revealed).
    final evalStats = state.stats.isNotEmpty
        ? state.stats
        : await ref.read(databaseRepositoryProvider).getStats(fen: currentFen);

    final isWhite = state.playerSide == Side.white;

    // tolerance: 1.0 keeps every candidate (winRates live in 0..1), so the
    // result is "all moves sorted by winRate desc → totalGames desc".
    // Taking the first N gives us the kCorrectMovesCount best moves.
    final correctUcis = evalStats
        .bestMovesFor(
          isWhite,
          tolerance: kCorrectMoveTolerance,
          minFrequency: kMinPlayedGames,
        )
        .map((s) => s.moveUci)
        .toSet();

    final wasCorrect = correctUcis.contains(uci);
    final wasBest = correctUcis.isEmpty
        ? false
        : correctUcis.first.contains(uci);

    if (!_recordedFens.contains(currentFen)) {
      _recordedFens.add(currentFen);
      await ref
          .read(databaseRepositoryProvider)
          .recordOpeningResult(fen: currentFen, wasCorrect: wasBest);
    }

    final annotation = await ref
        .read(databaseRepositoryProvider)
        .getOpeningPositionAnnotation(currentFen);

    // evalStats already contains the stats for the position the player
    // moved FROM — use them directly for the feedback panel.
    final currentStats = evalStats;

    state = state.copyWith(
      status: OpeningTrainerStatus.showingFeedback,
      liveStatus: OpeningTrainerStatus.showingFeedback,
      browseFen: newFen ?? currentFen,
      liveFen: newFen ?? currentFen,
      moves: newHistory,
      browseIndex: newHistory.length - 1,
      focusIndex: newHistory.length,
      stats: currentStats,
      liveStats: currentStats,
      playedUci: uci,
      wasCorrect: wasCorrect,
      wasBest: wasBest,

      annotation: annotation,
      browseLastMove: newHistory.last,
    );
  }

  Future<void> _loadStats(String fen) async {
    state = state.copyWith(
      status: OpeningTrainerStatus.loadingStats,
      liveStatus: OpeningTrainerStatus.loadingStats,
      browseFen: fen,
      liveFen: fen,
      stats: [],
      liveStats: [],
      clearFeedback: true,
      clearError: true,
    );

    try {
      final stats = await ref
          .read(databaseRepositoryProvider)
          .getStats(fen: fen);

      if (stats.isEmpty) {
        state = state.copyWith(
          status: OpeningTrainerStatus.noStats,
          liveStatus: OpeningTrainerStatus.noStats,
        );
        return;
      }

      final annotation = await ref
          .read(databaseRepositoryProvider)
          .getOpeningPositionAnnotation(fen);

      // If it's not the player's turn, move opponent automatically
      final pos = Chess.fromSetup(Setup.parseFen(fen));
      if (pos.turn != state.playerSide) {
        final opponentMove = _pickOpponentMove(stats);
        if (opponentMove == null) {
          state = state.copyWith(
            status: OpeningTrainerStatus.noStats,
            liveStatus: OpeningTrainerStatus.noStats,
          );
          return;
        }
        await Future.delayed(const Duration(milliseconds: kOpponentThinkingMs));
        final newFen = chess_utils.fenAfterMove(fen, opponentMove.moveUci);
        if (newFen == null) {
          state = state.copyWith(
            status: OpeningTrainerStatus.error,
            liveStatus: OpeningTrainerStatus.error,
            errorMessage: currentL10n().errorApplyingOpponentMove,
          );
          return;
        }

        final opponentGameMove = _buildGameMove(
          san: opponentMove.moveSan,
          uci: opponentMove.moveUci,
          history: state.moves,
        );
        final newHistory = [...state.moves, opponentGameMove];
        state = state.copyWith(
          moves: newHistory,
          browseIndex: newHistory.length - 1,
          focusIndex: newHistory.length,
          browseLastMove: newHistory.last,
        );

        await _loadStats(newFen);
        return;
      }

      // Player's turn at live position
      state = state.copyWith(
        status: OpeningTrainerStatus.waitingForPlayerMove,
        liveStatus: OpeningTrainerStatus.waitingForPlayerMove,
        stats: [], // no stats shown while waiting — would reveal best move
        liveStats: stats, // save for restore after browse
        annotation: annotation,
        clearFeedback: true,
      );
    } catch (e) {
      state = state.copyWith(
        status: OpeningTrainerStatus.error,
        liveStatus: OpeningTrainerStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  GameMove _buildGameMove({
    required String san,
    required String uci,
    required List<GameMove> history,
  }) {
    final halfMove = history.length % 2 == 0
        ? (state.playerSide == Side.white ? 0 : 1)
        : (state.playerSide == Side.white ? 1 : 0);
    final moveNumber = (history.length ~/ 2) + 1;
    return GameMove(
      gameId: _kTrainerGameId,
      moveNumber: moveNumber,
      halfMove: halfMove,
      san: san,
      uci: uci,
      game: state.game,
    );
  }

  String _fenAtIndex(int index) =>
      chess_utils.fenAfterIndex(index, state.moves);

  /// Picks an opponent move from the given statistics using weighted random selection.
  ///
  /// Moves are first sorted by [totalGames] descending, then limited to the top
  /// [kOpponentTopMoves] moves (the most frequent ones). The selection probability
  /// of each move is proportional to its [totalGames] count.
  ///
  /// If [stats] is empty, returns `null`. If all [totalGames] are zero, returns the first move.
  ///
  /// The selection algorithm:
  /// 1. Build a pool of the most frequent moves.
  /// 2. Compute the sum of [totalGames] over the pool.
  /// 3. Generate a random integer in `[0, totalWeight)`.
  /// 4. Iterate through the pool, subtracting each move's [totalGames] until the value becomes negative.
  /// 5. Return the move that caused the negative value.
  ///
  /// Returns `null` only when [stats] is empty.
  OpeningMoveStat? _pickOpponentMove(List<OpeningMoveStat> stats) {
    if (stats.isEmpty) return null;
    final candidates = [...stats]
      ..sort((a, b) => b.totalGames.compareTo(a.totalGames));
    final pool = candidates.take(kOpponentTopMoves).toList();
    if (pool.length == 1) return pool.first;
    final totalWeight = pool.fold<int>(0, (s, e) => s + e.totalGames);
    if (totalWeight == 0) return pool.first;

    // Safe weighted selection for any totalWeight (even > 2^32)
    var pick = (_rng.nextDouble() * totalWeight).floor();
    if (pick >= totalWeight) pick = totalWeight - 1;

    for (final s in pool) {
      pick -= s.totalGames;
      if (pick < 0) return s;
    }
    return pool.last;
  }
}
