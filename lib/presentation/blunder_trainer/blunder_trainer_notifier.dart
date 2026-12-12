// presentation/blunder_trainer/blunder_trainer_notifier.dart

import 'dart:math';

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_board_notifier.dart';
import 'package:chess_prove/presentation/shared/l10n.dart';

import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'blunder_trainer_state.dart';

part 'blunder_trainer_notifier.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerNotifier
// ─────────────────────────────────────────────────────────────────────────────

/// Orchestrates a complete blunder-trainer session.
///
/// ## Responsibilities
///
/// - **Session initialization** ([startSession]): fetches a mixed 50/50 batch
///   of error and non-error positions from the repository, shuffles the
///   result, and transitions the state from [BlunderTrainerPhase.criteria] to
///   [BlunderTrainerPhase.training].
///
/// - **Answer evaluation** ([answer]): compares the user's binary response
///   ("is this an error?") against the ground truth stored in
///   [BlunderTrainerPosition.isError], updates [BlunderTrainerStats], persists
///   a `reviewed = false` reset when the user fails to recognize a
///   previously-reviewed blunder, and **unlocks the underlying
///   [BlunderBoardNotifier]** via `unlockNavigator()` so
///   [BlunderTrainerDetailWrapper] can switch from its read-only "puzzle"
///   view to the fully interactive solved/exploration view (navigator,
///   engine, board flip, free moves).
///
/// - **Position advancement** ([next]): moves to the next position in the
///   current batch, or ends the session via [finish] once the batch is
///   exhausted — the results screen then lets the user review the session
///   and decide whether t  o start a new one.
///
/// - **Session termination** ([finish]): transitions to
///   [BlunderTrainerPhase.results] so the results widget is shown.
///
/// - **Session restart** ([restart]): goes back to
///   [BlunderTrainerPhase.criteria] keeping the last criteria, so the user
///   can adjust them or start again with the same filters.
///
/// ## 50/50 mix strategy
///
/// [_buildPositions] fetches [kTrainerBatchSize] error positions and
/// [kTrainerBatchSize] non-error positions separately, then interleaves them
/// randomly. If one pool is smaller than the other the shorter list is used
/// for both sides, ensuring the 50/50 split is maintained within each batch.
///
/// ## FEN computation
///
/// Each [BlunderTrainerPosition.fen] is computed via
/// `chess_utils.computeFenBefore`, which replays the move list to find the
/// board position immediately before the training move was played. This is
/// the same strategy used by [BlunderDetailWrapper].
@riverpod
class BlunderTrainerNotifier extends _$BlunderTrainerNotifier {
  @override
  BlunderTrainerState build() => const BlunderTrainerState();

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Pre-fills the criteria of the setup phase without starting a session.
  void suggestCriteria(BlunderTrainerCriteria criteria) {
    state = state.copyWith(criteria: criteria);
  }

  /// Loads a new batch of positions matching [criteria] and transitions to
  /// [BlunderTrainerPhase.training].
  ///
  /// Shows [BlunderTrainerState.isLoadingBatch] = true during the async load.
  /// Sets [BlunderTrainerState.loadError] and stays in the criteria phase if
  /// the repository call fails or returns no positions.
  Future<void> startSession(BlunderTrainerCriteria criteria) async {
    state = state.copyWith(
      criteria: criteria,
      isLoadingBatch: true,
      loadError: null,
    );

    try {
      final positions = await _buildPositions(criteria);

      if (positions.isEmpty) {
        // No positions matched the criteria — stay in criteria phase and
        // surface a user-friendly message.
        state = state.copyWith(
          isLoadingBatch: false,
          loadError: currentL10n().noPositionsFound,
        );
        return;
      }
      ref.read(engineEnabledProvider.notifier).disable();
      state = state.copyWith(
        phase: BlunderTrainerPhase.training,
        positions: positions,
        currentIndex: 0,
        stats: const BlunderTrainerStats(),
        isAnswered: false,
        lastAnswerCorrect: null,
        isLoadingBatch: false,
        loadError: null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingBatch: false,
        loadError: currentL10n().errorLoadingPositions('$e'),
      );
    }
  }

  /// Records the user's answer for the current position and updates stats.
  ///
  /// [userSaysIsError] is `true` when the user taps "Sí, es un error" and
  /// `false` when they tap "No es un error".
  ///
  /// ## Side effects
  ///
  /// When the user answers *incorrectly* on a position that is a blunder or
  /// opportunity AND that position was previously marked as reviewed
  /// (`gameMoveAnnotation.reviewed == true`), the reviewed flag is reset to
  /// `false` in the database. This ensures the position resurfaces in the
  /// standard blunder review list, prompting re-study.
  ///
  /// ## State transition
  ///
  /// Sets [BlunderTrainerState.isAnswered] = true and
  /// [BlunderTrainerState.lastAnswerCorrect] so the exercise widget can
  /// replace the answer buttons with the feedback panel.
  Future<void> answer(bool userSaysIsError) async {
    final positions = state.positions;
    final idx = state.currentIndex;
    if (idx >= positions.length) return;

    final position = positions[idx];
    final isCorrect = userSaysIsError == position.isError;

    // ── Persist reviewed=false when the user fails a reviewed blunder ──────
    //── or  reviewed=true when the user find a unreviewed blunder ──────
    // Only applies to error positions (non-errors have no "reviewed" concept
    // that needs resetting).
    if (!isCorrect && position.isError) {
      final annotation = position.gameMove.gameMoveAnnotation;
      if (annotation?.reviewed == true) {
        try {
          final repo = ref.read(databaseRepositoryProvider);
          await repo.setMoveReviewed(
            position.gameMove.gameId,
            position.gameMove.moveNumber,
            position.gameMove.halfMove,
            false, // reset to unreviewed
          );
        } catch (_) {
          // Persistence failure is non-fatal — the session continues.
          // The reviewed flag will be reset on the next full blunder-review
          // screen load.
        }
      }
    }
    if (isCorrect && position.isError) {
      final annotation = position.gameMove.gameMoveAnnotation;
      if (annotation?.reviewed == false) {
        try {
          final repo = ref.read(databaseRepositoryProvider);
          await repo.setMoveReviewed(
            position.gameMove.gameId,
            position.gameMove.moveNumber,
            position.gameMove.halfMove,
            true, // reset to unreviewed
          );
        } catch (_) {
          // Persistence failure is non-fatal — the session continues.
          // The reviewed flag will be reset on the next full blunder-review
          // screen load.
        }
      }
    }
    if (position.isError) {
      // Update seen and correct counters
      try {
        final repo = ref.read(databaseRepositoryProvider);

        repo.incrementAnnotationStats(position.gameMove, isCorrect: isCorrect);
      } catch (_) {
        // Persistence failure is non-fatal — the session continues.
        // The counters will not be updated
      }
      // ── Mirror the persisted increment into the in-memory entity ──────────
      // The panel reads annotation.timesSeen / timesCorrect directly from the
      // position snapshot; without this update it would show stale pre-answer
      // values for the remainder of the session.
      final ann = position.gameMove.gameMoveAnnotation;
      if (ann != null) {
        final updatedAnnotation = ann.copyWith(
          timesSeen: ann.timesSeen + 1,
          timesCorrect: ann.timesCorrect + (isCorrect ? 1 : 0),
        );
        // Update liveAnnotation only — gameMove stays untouched so the board
        // provider's family key (gameMove, allMoves, fen) remains stable across
        // this state update.
        final updatedPositions = positions.toList();
        updatedPositions[idx] = position.copyWith(
          liveAnnotation: updatedAnnotation,
        );

        state = state.copyWith(
          positions: updatedPositions,
          // stats, isAnswered, lastAnswerCorrect are applied further below
        );
      }
    }

    // ── Update stats ───────────────────────────────────────────────────────
    final oldStats = state.stats;
    final BlunderTrainerStats newStats;

    if (position.isError) {
      newStats = oldStats.copyWith(
        seen: oldStats.seen + 1,
        errorsShown: oldStats.errorsShown + 1,
        errorsCorrect: oldStats.errorsCorrect + (isCorrect ? 1 : 0),
      );
    } else {
      newStats = oldStats.copyWith(
        seen: oldStats.seen + 1,
        nonErrorsShown: oldStats.nonErrorsShown + 1,
        nonErrorsCorrect: oldStats.nonErrorsCorrect + (isCorrect ? 1 : 0),
      );
    }

    state = state.copyWith(
      stats: newStats,
      isAnswered: true,
      lastAnswerCorrect: isCorrect,
    );

    // ── Unlock the underlying board ─────────────────────────────────────────
    // Transitions BlunderTrainerBoardState.phase from `puzzle` to `solved` with
    // navigatorUnlocked = true (a one-way ratchet — see
    // BlunderTrainerBoardState.copyWith). From this point
    // [BlunderTrainerDetailWrapper] renders the fully interactive
    // solved/exploration view: free navigation, free moves, engine panel,
    // board flip.
    //
    // Must be called AFTER the state update above so that any rebuild
    // triggered by unlockNavigator() already sees isAnswered = true (the
    // wrapper reads `widget.isAnswered`, which is derived from this
    // notifier's state in BlunderTrainerExerciseWidget).
    try {
      final boardNotifier = ref.read(
        blunderTrainerBoardProvider(
          position.gameMove,
          position.allMoves,
          position.fen,
        ).notifier,
      );
      boardNotifier.unlockNavigator();
    } catch (_) {
      // The board provider may not have been read yet if the wrapper has not
      // built (e.g. in tests that call answer() directly). Non-fatal — the
      // wrapper will read the provider with isAnswered = true on its next
      // build and unlockNavigator() is idempotent via the ratchet flag, so a
      // subsequent natural read still yields the unlocked state once the
      // wrapper itself triggers it.
    }
  }

  /// Advances to the next position, or ends the session once the batch is
  /// exhausted.
  ///
  /// If [currentIndex] + 1 reaches `positions.length`, [finish] is called
  /// instead of loading more positions — the results screen then shows the
  /// session summary and lets the user start a new one if they want.
  Future<void> next() async {
    final nextIndex = state.currentIndex + 1;
    ref.read(engineEnabledProvider.notifier).disable();

    if (nextIndex < state.positions.length) {
      // Still have positions in the current batch — advance normally.
      state = state.copyWith(
        currentIndex: nextIndex,
        isAnswered: false,
        lastAnswerCorrect: null,
      );
      return;
    }

    // Batch exhausted — end the session.
    finish();
  }

  /// Transitions to [BlunderTrainerPhase.results] to display session stats.
  void finish() {
    state = state.copyWith(phase: BlunderTrainerPhase.results);
    ref.read(engineEnabledProvider.notifier).disable();
  }

  /// Returns to [BlunderTrainerPhase.criteria], discarding the finished
  /// session but keeping the last criteria.
  /// Called when the user taps "New session" from the results screen.
  ///   The criteria are kept so the setup sheet opens with the same filters.
  void restart() {
    state = BlunderTrainerState(criteria: state.criteria);
    ref.read(engineEnabledProvider.notifier).disable();
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  /// Fetches and builds a shuffled 50/50 batch of training positions.
  ///
  /// ## Algorithm
  ///
  /// 1. Fetch up to [kTrainerBatchSize] error positions from the repository
  ///    via `getErrorMovesForTraining`.
  /// 2. Fetch up to [kTrainerBatchSize] non-error positions via
  ///    `getNonErrorMovesForTraining`.
  /// 3. Cap both lists to `min(errors.length, nonErrors.length)` so the mix
  ///    is exactly 50/50 — no type appears more often than the other.
  /// 4. Convert each [GameMove] to a [BlunderTrainerPosition] by computing
  ///    the FEN and loading the full move list.
  /// 5. Combine the error and non-error position lists and shuffle the
  ///    result so the ordering during the session is unpredictable.
  ///
  /// Step 4 is the most expensive part (one `getGameMoves` call per unique
  /// game). Moves from the same game share a move list, so results are cached
  /// by `gameId` to avoid redundant repository calls.
  Future<List<BlunderTrainerPosition>> _buildPositions(
    BlunderTrainerCriteria criteria,
  ) async {
    final repo = ref.read(databaseRepositoryProvider);

    // ── 1 & 2: Fetch both pools in parallel ───────────────────────────────
    // Explicitly typed as List<Future<List<GameMove>>> so Future.wait infers
    // List<List<GameMove>> rather than List<dynamic>.
    final futures = <Future<List<GameMove>>>[
      repo.getErrorMovesForTraining(criteria: criteria),
      repo.getNonErrorMovesForTraining(
        limit: criteria.errorCount,
        minMoveNumber: kMinMoveNumberForNonError,
      ),
    ];

    final results = await Future.wait(futures);

    final errorMoves = results[0];
    final nonErrorMoves = results[1];

    // ── 3: Balance the two pools ───────────────────────────────────────────
    final pairCount = min(errorMoves.length, nonErrorMoves.length);
    if (pairCount == 0) return [];

    final balancedErrors = errorMoves.take(pairCount).toList();
    final balancedNonErrors = nonErrorMoves.take(pairCount).toList();

    // ── 4: Build BlunderTrainerPosition for each move ─────────────────────
    // Cache allMoves by gameId to avoid redundant repository calls when
    // multiple training moves belong to the same game.
    final moveListCache = <String, List<GameMove>>{};

    Future<BlunderTrainerPosition?> buildPosition(
      GameMove move,
      bool isError,
    ) async {
      try {
        // Load the full game move list (cached per game).
        final allMoves = moveListCache[move.gameId] ??= await repo.getGameMoves(
          move.gameId,
        );

        // Compute the FEN of the position before this move was played.
        // This is the same computation performed by BlunderDetailWrapper.
        final fen = chess_utils.computeFenBefore(
          move,
          allMoves,
          initialFen: move.game?.initialFen,
        );

        return BlunderTrainerPosition(
          gameMove: move,
          isError: isError,
          fen: fen,
          allMoves: allMoves,
        );
      } catch (_) {
        // Skip positions whose FEN cannot be computed (malformed game data).
        return null;
      }
    }

    final finalErrors = await Future.wait(
      balancedErrors.map((m) => buildPosition(m, true)).toList(),
    );
    final finalNonErrors = await Future.wait(
      balancedNonErrors.map((m) => buildPosition(m, false)).toIList(),
    );

    final random = Random();

    for (final nonError in finalNonErrors) {
      // Choose a random place between the actual elements of finalErrors
      final index = random.nextInt(finalErrors.length + 1);
      finalErrors.insert(index, nonError);
    }

    // Filter out any positions that failed FEN computation.
    final validPositions = finalErrors
        .whereType<BlunderTrainerPosition>()
        .toList();

    return validPositions;
  }
}
