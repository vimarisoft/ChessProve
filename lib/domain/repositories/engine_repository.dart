// lib/domain/repositories/engine_repository.dart
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';

// =============================================================================
// ENGINE REPOSITORY CONTRACT
// =============================================================================

/// Contract for a chess engine that communicates via the UCI protocol.
///
/// Implementations wrap a native engine process (Stockfish, Lc0/Maia, etc.)
/// and expose a uniform async/stream API. All engine I/O is serialized
/// internally; callers do not need to synchronize concurrent calls manually.
///
/// Each implementation lists the strengths it can play at in [levels] and
/// translates a chosen [EngineLevel] into its own engine settings on every
/// call, so a weak opponent never leaks into a full-strength evaluation.
///
/// ## Typical lifecycle
/// ```dart
/// await engine.start();
///
/// // Stream-based incremental analysis:
/// engine.analyze(fen: fen, moveTimeMs: 3000).listen((variants) { ... });
///
/// // Single-shot full analysis:
/// final result = await engine.analyzeFully(fen: fen, moveTimeMs: 2000);
///
/// // Playing at a limited strength:
/// await engine.analyzeFully(fen: fen, level: engine.levels.first);
/// ```
abstract class EngineRepository {
  // ---------------------------------------------------------------------------
  // Levels
  // ---------------------------------------------------------------------------

  /// Strengths this engine can play at, weakest first.
  ///
  /// Passing any other [EngineLevel] to [analyze] or [analyzeFully] throws an
  /// [ArgumentError].
  List<EngineLevel> get levels;

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  /// Ensures the engine process is alive and ready to accept UCI commands.
  ///
  /// Idempotent: calling [start] on an already-running engine is a no-op.
  /// If the engine was previously [dispose]d, [start] recreates the process.
  ///
  /// [level] lets an engine load what that level needs up front (Maia loads
  /// the network of the level); engines that do not need it ignore it.
  Future<void> start({EngineLevel? level});

  /// Stops any ongoing analysis without terminating the engine process.
  ///
  /// After this call the engine remains idle and ready for new commands.
  /// Calling [stop] when no analysis is running is a no-op.
  Future<void> stop();

  /// Releases all resources held by the engine.
  ///
  /// Sends `quit` to the engine process and waits for it to exit. A later
  /// [start] opens a new process.
  ///
  /// Prefer awaiting [waitForIdle] before calling [dispose] to avoid
  /// interrupting an in-progress analysis mid-search.
  ///
  /// ```dart
  /// await engine.waitForIdle();
  /// await engine.dispose();
  /// ```
  Future<void> dispose();

  // ---------------------------------------------------------------------------
  // Analysis state
  // ---------------------------------------------------------------------------

  /// Whether the engine is currently executing a search.
  ///
  /// Returns `true` from the moment an [analyze] or [analyzeFully] call begins
  /// (including its settling delay and stop/isready barrier) until the search
  /// reaches `bestmove` or is superseded by a newer call.
  ///
  /// Use [waitForIdle] when you need to *wait* for the engine to become idle,
  /// rather than polling this getter.
  bool get isAnalyzing;

  /// Returns a [Future] that completes as soon as the engine is idle.
  ///
  /// If no analysis is currently running, the returned future completes
  /// immediately. Otherwise it completes when the active analysis emits
  /// `bestmove` (or is cancelled by a newer call).
  ///
  Future<void> waitForIdle();

  // ---------------------------------------------------------------------------
  // Streaming analysis
  // ---------------------------------------------------------------------------

  /// Starts an analysis of [fen] and streams incremental [EngineVariant] lists.
  ///
  /// Each emitted list contains the best lines found so far (up to [multiPV]
  /// variations), sorted by rank. The stream completes automatically when the
  /// engine emits `bestmove`.
  ///
  /// ## Concurrency
  ///
  /// Only one analysis can be active at a time. The behavior when a new call
  /// arrives while a previous analysis is still running is controlled by
  /// [waitForCompletion]:
  ///
  /// - `false` (default): the previous analysis is cancelled immediately
  ///   (its stream closes silently) and the new one starts right away.
  ///   This preserves the original behavior and is safe for most use cases.
  ///
  /// - `true`: the new call **waits** for the previous analysis to reach its
  ///   natural `bestmove` before starting. Use this when the player moves
  ///   while an analysis is running and you want the engine to finish thinking
  ///   about the previous position before beginning the new one.
  ///
  /// ## Parameters
  ///
  /// - [fen]: Position to analyze, in FEN notation.
  /// - [multiPV]: Number of principal variations to report (default = 3).
  /// - [depth]: Target search depth in plies (optional).
  /// - [moveTimeMs]: Maximum search time in milliseconds (optional).
  ///   At least one of [depth] or [moveTimeMs] should be provided. When both
  ///   are given, the engine stops as soon as *either* condition is met.
  /// - [level]: Strength to play at, one of [levels]; null means full
  ///   strength. Engines whose levels fix the search (Maia searches a single
  ///   node) ignore [depth] and [moveTimeMs] for a level.
  /// - [waitForCompletion]: When `true`, waits for any active analysis to
  ///   finish naturally before starting this one. Defaults to `false`.
  Stream<List<EngineVariant>> analyze({
    required String fen,
    int multiPV = 3,
    int? depth,
    int? moveTimeMs,
    EngineLevel? level,
    bool waitForCompletion = false,
  });

  // ---------------------------------------------------------------------------
  // Single-shot analysis
  // ---------------------------------------------------------------------------

  /// Runs a full analysis of [fen] and returns the final result.
  ///
  /// Unlike [analyze], this method does not stream intermediate updates.
  /// It waits for the engine to emit `bestmove` and then returns an
  /// [AnalysisFinalResult] containing:
  ///
  /// - [AnalysisFinalResult.bestMove]: the engine's chosen move, with its
  ///   evaluation taken from the last matching `info` line. If the engine
  ///   uses temperature and selects a move that never appeared in an `info`
  ///   PV, [EngineVariant.centipawns] will be `0` and [EngineVariant.mateIn]
  ///   will be `null`.
  /// - [AnalysisFinalResult.variants]: all principal variations collected
  ///   during the search.
  ///
  /// Returns `null` if the analysis was superseded by a newer call before
  /// `bestmove` was received.
  ///
  /// ## Concurrency
  ///
  /// The [waitForCompletion] parameter behaves identically to its counterpart
  /// in [analyze]: `false` (default) cancels any prior analysis immediately;
  /// `true` waits for it to finish naturally first.
  ///
  /// ## Parameters
  ///
  /// - [fen]: Position to analyze, in FEN notation.
  /// - [multiPV]: Number of principal variations (default = 1).
  /// - [depth]: Target search depth in plies (optional).
  /// - [moveTimeMs]: Maximum search time in milliseconds (optional).
  /// - [level]: Strength to play at, one of [levels]; null means full
  ///   strength.
  /// - [waitForCompletion]: When `true`, waits for any active analysis to
  ///   finish naturally before starting this one. Defaults to `false`.
  Future<AnalysisFinalResult?> analyzeFully({
    required String fen,
    int multiPV = 1,
    int? depth,
    int? moveTimeMs,
    EngineLevel? level,
    bool waitForCompletion = false,
  });
}
