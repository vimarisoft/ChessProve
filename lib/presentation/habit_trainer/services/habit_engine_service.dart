// lib/presentation/habit_trainer/services/habit_engine_service.dart
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/repositories/engine_repository.dart';
import 'package:chess_prove/presentation/habit_trainer/habit_trainer_constants.dart';
import 'package:chess_prove/presentation/habit_trainer/move_evaluation_result.dart';
import 'package:chess_prove/presentation/habit_trainer/opponent_move_outcome.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/engine/engine_repository_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Ref;

/// All engine work of the habit trainer.
///
/// Positions are always evaluated by Stockfish at full strength, so the player
/// is measured against the objectively best continuation; the opponent's moves
/// come from the engine and level the player chose. Both engines stay alive
/// for the whole session. The service keeps no state; the notifier creates it
/// with its own [Ref], so it lives exactly as long as the session.
///
/// Centipawn values are from the player's perspective unless stated otherwise.
class HabitEngineService {
  const HabitEngineService(this._ref);

  final Ref _ref;

  EngineRepository _engine(EngineType type) =>
      _ref.read(engineRepositoryProvider(type));

  // ── Engines ────────────────────────────────────────────────────────────────

  /// Starts the evaluator and the engine of [opponentLevel], one after the
  /// other, so the first search does not pay for the start-up.
  Future<void> prepare(EngineLevel opponentLevel) async {
    await _engine(EngineType.stockfish).start();
    if (opponentLevel.engine != EngineType.stockfish) {
      await _engine(opponentLevel.engine).start(level: opponentLevel);
    }
  }

  // ── Evaluation (Stockfish, full strength) ──────────────────────────────────

  /// Top [multiPv] lines for [fen]; throws when the engine returns nothing.
  Future<AnalysisFinalResult> analyzePosition(
    String fen, {
    int multiPv = kHabitEngineMultiPV,
    int moveTimeMs = kHabitEngineMoveTimeNVariantsMs,
  }) async {
    // Be sure the analysis panel is not using the engine.
    _ref.read(engineEnabledProvider.notifier).disable();
    final engine = _engine(EngineType.stockfish);
    await engine.start();
    final result = await engine.analyzeFully(
      fen: fen,
      multiPV: multiPv,
      depth: kHabitEngineDepth,
      moveTimeMs: moveTimeMs,
      waitForCompletion: true,
    );
    if (result == null || result.variants.isEmpty) {
      throw Exception('Engine returned no variants for: $fen');
    }
    return result;
  }

  /// Habit 1: the opponent's best replies at [fen], where it is the player's
  /// turn. The turn is flipped so the engine searches for the opponent.
  Future<AnalysisFinalResult> analyzeOpponentReplies(String fen) =>
      analyzePosition(chess_utils.flipTurnInFen(fen));

  /// Habit 2 baseline: the position before the player moves.
  ///
  /// Returns null when the engine fails; the move quality then falls back to
  /// [MoveQuality.good] instead of blocking the session.
  Future<AnalysisFinalResult?> evaluateBefore(String fen) async {
    try {
      return await analyzePosition(fen);
    } catch (_) {
      return null;
    }
  }

  /// Scores [uci] against [analysis], the lines found before the move.
  ///
  /// * Path A: [uci] is one of the analyzed lines, so no search is needed.
  /// * Path B: otherwise a short search evaluates the resulting position.
  ///
  /// A failed Path B search yields a penalty above [kMistakeThresholdCp], the
  /// conservative choice when the real quality is unknown.
  Future<MoveEvaluationResult> scoreMove({
    required String uci,
    required AnalysisFinalResult? analysis,
  }) async {
    const missed = MoveEvaluationResult(
      evalBefore: 0,
      evalAfter: -kMissedTopNPenaltyCp,
    );
    if (analysis == null || analysis.variants.isEmpty) return missed;

    final topScore = analysis.posCentipawns;
    for (final variant in analysis.variants) {
      if (variant.uciMove == uci) {
        return MoveEvaluationResult(
          evalBefore: topScore,
          evalAfter: variant.compCentipawns,
        );
      }
    }

    final fenAfter = chess_utils.fenAfterMove(analysis.fen, uci);
    if (fenAfter == null) throw Exception('Illegal move: $uci');

    try {
      final result = await analyzePosition(
        fenAfter,
        multiPv: 1,
        moveTimeMs: kHabitEngineMoveTimeGuessEvalMs,
      );
      // The position is seen from the other side, so the sign flips.
      return MoveEvaluationResult(
        evalBefore: topScore,
        evalAfter: -result.posCentipawns,
      );
    } catch (_) {
      return missed;
    }
  }

  // ── Opponent ───────────────────────────────────────────────────────────────

  /// Asks the engine of [level] for its move at [fen] and applies it.
  ///
  /// Throws on engine failure or an illegal move.
  Future<OpponentMoveOutcome> playOpponentMove({
    required String fen,
    required List<GameMove> history,
    required EngineLevel level,
  }) async {
    // Be sure the analysis panel is not using the engine.
    _ref.read(engineEnabledProvider.notifier).disable();
    final engine = _engine(level.engine);
    await engine.start(level: level);
    final result = await engine.analyzeFully(
      fen: fen,
      multiPV: 1,
      depth: kHabitEngineDepth,
      moveTimeMs: kHabitEngineMoveTime1VariantMs,
      level: level,
      waitForCompletion: true,
    );
    if (result == null) throw Exception('Engine returned no move for: $fen');

    return applyOpponentMove(
      fen: fen,
      history: history,
      uci: result.bestMove.uciLine,
    );
  }
}
