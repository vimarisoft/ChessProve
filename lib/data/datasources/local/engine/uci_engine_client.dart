// lib/data/datasources/local/engine/uci_engine_client.dart
import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/data/datasources/local/engine/uci_option.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_process.dart';
import 'package:chess_prove/data/extensions/uci_lines_extension.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:synchronized/synchronized.dart';

/// UCI protocol over a [UciProcess]: handshake, searches, `stop` and shutdown.
///
/// Knows nothing about a particular engine; the repositories decide which
/// process to open and which options to send.
///
/// ## Stream handling
///
/// Engine output is a broadcast stream without buffering, so every command
/// that expects a reply subscribes first and writes second.
///
/// ## Concurrency
///
/// - `_lock` serializes every UCI search (`go` ... `bestmove`) on the single
///   process so two `go` commands can never overlap on the wire.
/// - `_requestSeq` / `_minValidSeq` track supersession: a `waitForCompletion: false`
///   call bumps `_minValidSeq`, interrupts any search currently running on the
///   wire with `stop`, and skips any older queued `waitForCompletion: false`
///   searches before they send `go`.
/// - `controller.onCancel` interrupts only its own search if it is currently
///   running on the wire and has not already been superseded.
///
/// [analyze] is built on a [StreamController] instead of `async*` because the
/// search must run inside `Lock.synchronized`, and an `async*` generator
/// cannot yield from a nested callback.
class UciEngineClient {
  UciEngineClient({
    required this.name,
    required UciProcessFactory open,
    this.readyTimeout = const Duration(seconds: 20),
  }) : _open = open;

  /// Label used in log messages.
  final String name;

  /// Maximum wait for the `readyok` of the start-up handshake.
  final Duration readyTimeout;

  final UciProcessFactory _open;

  UciProcess? _process;
  Future<void>? _starting;

  final _lock = Lock();
  int _requestSeq = 0;
  int _minValidSeq = 0;
  bool _searchingOnWire = false;
  int _pendingSearches = 0;
  Completer<void>? _idleCompleter;

  void _beginPending() {
    _pendingSearches++;
    _idleCompleter ??= Completer<void>();
  }

  void _endPending() {
    if (_pendingSearches > 0) _pendingSearches--;
    if (_pendingSearches == 0) {
      final done = _idleCompleter;
      _idleCompleter = null;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  /// Opens the process and runs the UCI handshake.
  ///
  /// [initCommands] are written right after the process opens and must end
  /// with `isready`; engines that need options before `uci` (such as a weights
  /// file) pass their own.
  ///
  /// Idempotent: concurrent calls share one start, and a running engine is
  /// left untouched. A failed start leaves no engine behind, so it can be
  /// retried.
  Future<void> start({String initCommands = 'uci\nisready\n'}) =>
      _starting ??= _start(initCommands).whenComplete(() => _starting = null);

  Future<void> _start(String initCommands) async {
    if (_process != null) return;

    final process = await _open();
    _process = process;
    try {
      await _waitForReadyOk(timeout: readyTimeout, commands: initCommands);
    } catch (_) {
      _process = null;
      await _release(process);
      rethrow;
    }
  }

  /// Sends `quit` and waits for the process to exit.
  ///
  /// Prefer awaiting [waitForIdle] first. A later [start] opens a new process.
  Future<void> dispose() async {
    final process = _process;
    if (process == null) return;
    try {
      await _release(process);
    } finally {
      _process = null;
    }
  }

  /// Waits until the engine is idle, then replaces the process with a new one.
  ///
  /// Used when something loaded at start-up changes (Maia's network). Callers
  /// must not start another search while the restart is in progress.
  Future<void> restart({String initCommands = 'uci\nisready\n'}) async {
    await waitForIdle();
    await dispose();
    await start(initCommands: initCommands);
  }

  Future<void> _release(UciProcess process) async {
    try {
      process.send('quit\n');
    } catch (_) {}
    await process.dispose();
  }

  /// Stops the current search and waits until the engine is idle again.
  Future<void> stop() async {
    _minValidSeq = ++_requestSeq;
    if (_process == null) return;
    await _waitForReadyOk(
      timeout: const Duration(seconds: 10),
      commands: 'stop\nisready\n',
    );
    await waitForIdle();
  }

  // ---------------------------------------------------------------------------
  // Analysis state
  // ---------------------------------------------------------------------------

  /// True while a search is running or queued.
  bool get isAnalyzing => _pendingSearches > 0;

  /// Completes when the engine has no active or queued searches; immediately
  /// if already idle.
  Future<void> waitForIdle() => _idleCompleter?.future ?? Future.value();

  // ---------------------------------------------------------------------------
  // Streaming analysis
  // ---------------------------------------------------------------------------

  /// Streams the lines found so far each time the engine reports a new `pv`.
  ///
  /// With [waitForCompletion] false, a running search is cancelled and this
  /// one starts as soon as the engine is idle. With true, the search queues
  /// behind any other queued search and waits for its `bestmove`.
  Stream<List<EngineVariant>> analyze({
    required String fen,
    int multiPV = 3,
    int? depth,
    int? moveTimeMs,
    int? nodes,
    List<UciOption>? options,
    bool waitForCompletion = false,
  }) {
    final mySeq = ++_requestSeq;
    if (!waitForCompletion) {
      _minValidSeq = mySeq;
      if (_searchingOnWire) {
        _process?.send('stop\n');
      }
    }

    var cancelled = false;
    var sentGo = false;
    var finished = false;

    late final StreamController<List<EngineVariant>> controller;
    controller = StreamController<List<EngineVariant>>(
      onCancel: () {
        cancelled = true;
        // Stop the wire search only if this call is the one currently running
        // and has not already been superseded by a newer search.
        if (sentGo &&
            !finished &&
            (waitForCompletion || mySeq >= _minValidSeq)) {
          _process?.send('stop\n');
        }
      },
    );

    bool isSuperseded() =>
        cancelled || (!waitForCompletion && mySeq < _minValidSeq);

    _beginPending();

    Future<void> runSearch() async {
      try {
        final process = await _prepareSearch(isSuperseded);
        if (process == null) return;

        _searchingOnWire = true;
        sentGo = true;

        final rawLines = <String>[];
        final linesDone = Completer<void>();
        // Subscribe to broadcast output before sending `go` so nothing is lost.
        final sub = process.lines.listen(
          (line) {
            rawLines.add(line);
            final isBestmove = line.startsWith('bestmove');
            if (!isSuperseded() &&
                (isBestmove ||
                    (line.startsWith('info') && line.contains(' pv ')))) {
              final variants = rawLines.toEngineVariants(fen);
              if (variants.isNotEmpty && !controller.isClosed) {
                controller.add(variants);
              }
            }
            // Even when superseded, keep draining until `bestmove` so the next
            // search starts on a clean engine stream.
            if (isBestmove && !linesDone.isCompleted) {
              linesDone.complete();
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!linesDone.isCompleted) {
              linesDone.completeError(error, stackTrace);
            }
          },
          onDone: () {
            if (!linesDone.isCompleted) linesDone.complete();
          },
        );

        try {
          _send(
            _searchCommands(fen, multiPV, depth, moveTimeMs, nodes, options),
          );
          await linesDone.future;
        } finally {
          await sub.cancel();
        }
      } catch (error, stackTrace) {
        if (!cancelled && !controller.isClosed) {
          controller.addError(error, stackTrace);
        }
      } finally {
        _searchingOnWire = false;
        finished = true;
        _endPending();
        if (!controller.isClosed) {
          await controller.close();
        }
      }
    }

    unawaited(_lock.synchronized(runSearch));

    return controller.stream;
  }

  // ---------------------------------------------------------------------------
  // Single-shot analysis
  // ---------------------------------------------------------------------------

  /// Runs one search and returns its `bestmove` with the collected lines.
  ///
  /// Returns null when a newer search supersedes this one first. Concurrency
  /// follows the same rules as [analyze].
  Future<AnalysisFinalResult?> analyzeFully({
    required String fen,
    int multiPV = 1,
    int? depth,
    int? moveTimeMs,
    int? nodes,
    List<UciOption>? options,
    bool waitForCompletion = false,
  }) {
    final mySeq = ++_requestSeq;
    if (!waitForCompletion) {
      _minValidSeq = mySeq;
      if (_searchingOnWire) {
        _process?.send('stop\n');
      }
    }

    bool isSuperseded() => !waitForCompletion && mySeq < _minValidSeq;

    _beginPending();

    return _lock.synchronized(() async {
      try {
        final process = await _prepareSearch(isSuperseded);
        if (process == null) return null;

        _searchingOnWire = true;

        final scores = <int, ({int cp, int? mate, String pv})>{};
        final rawLines = <String>[];
        String? bestUci;

        final linesDone = Completer<void>();
        final sub = process.lines.listen(
          (line) {
            rawLines.add(line);
            if (line.startsWith('info')) {
              final pv = chess_utils.pvField(line);
              if (pv.isNotEmpty) {
                scores[chess_utils.intField(line, 'multipv') ?? 1] = (
                  cp: chess_utils.intField(line, 'cp') ?? 0,
                  mate: chess_utils.intField(line, 'mate'),
                  pv: pv,
                );
              }
            } else if (line.startsWith('bestmove')) {
              bestUci = chess_utils.extractMoveFromBestmove(line);
              if (!linesDone.isCompleted) linesDone.complete();
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!linesDone.isCompleted) {
              linesDone.completeError(error, stackTrace);
            }
          },
          onDone: () {
            if (!linesDone.isCompleted) linesDone.complete();
          },
        );

        try {
          _send(
            _searchCommands(fen, multiPV, depth, moveTimeMs, nodes, options),
          );
          await linesDone.future;
        } finally {
          await sub.cancel();
        }

        if (isSuperseded()) return null;

        final uci = bestUci;
        if (uci == null) return null;

        // The score comes from the first line whose pv starts with the bestmove.
        // With randomized move selection it may be missing; cp falls back to 0.
        ({int cp, int? mate, String pv})? match;
        for (final score in scores.values) {
          if (score.pv.startsWith(uci)) {
            match = score;
            break;
          }
        }

        return AnalysisFinalResult(
          fen: fen,
          variants: rawLines.toEngineVariants(fen),
          bestMove: EngineVariant(
            fen: fen,
            rank: 1,
            centipawns: match?.cp ?? 0,
            mateIn: match?.mate,
            uciLine: uci,
            sanLine: chess_utils.uciToSan(fen, uci) ?? uci,
          ),
        );
      } finally {
        _searchingOnWire = false;
        _endPending();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Runs the pre-search `stop`/`isready` barrier and returns the active
  /// [UciProcess], or `null` if the search was cancelled or superseded first.
  Future<UciProcess?> _prepareSearch(bool Function() isSuperseded) async {
    if (isSuperseded()) return null;
    if (_process == null) {
      throw StateError('$name engine is not started');
    }
    await _waitForReadyOk(
      timeout: const Duration(seconds: 10),
      commands: 'stop\nisready\n',
    );
    if (isSuperseded()) return null;
    final process = _process;
    if (process == null) {
      throw StateError('$name engine is not started');
    }
    return process;
  }

  /// One `setoption` line per option.
  String _optionCommands(Iterable<UciOption> options) => options
      .map((option) => 'setoption name ${option.name} value ${option.value}\n')
      .join();

  /// MultiPV, the options, the position and the `go` line.
  String _searchCommands(
    String fen,
    int multiPV,
    int? depth,
    int? moveTimeMs,
    int? nodes,
    List<UciOption>? options,
  ) {
    final commands = StringBuffer('setoption name MultiPV value $multiPV\n');
    if (options != null) commands.write(_optionCommands(options));
    commands.write('position fen $fen\ngo');
    if (depth != null) commands.write(' depth $depth');
    if (moveTimeMs != null) commands.write(' movetime $moveTimeMs');
    if (nodes != null) commands.write(' nodes $nodes');
    commands.write('\n');
    return commands.toString();
  }

  void _send(String commands) {
    final process = _process;
    if (process == null) {
      throw StateError('$name engine is not started');
    }
    _log('<- ${commands.trimRight()}');
    process.send(commands);
  }

  /// Subscribes to the output first, then writes [commands], and completes on
  /// `readyok`. Throws [TimeoutException] after [timeout].
  Future<void> _waitForReadyOk({
    required Duration timeout,
    required String commands,
  }) async {
    final process = _process;
    if (process == null) {
      throw StateError('$name engine is not started');
    }
    final ready = Completer<void>();
    final subscription = process.lines.listen(
      (line) {
        if (line.trim() == 'readyok' && !ready.isCompleted) ready.complete();
      },
      onDone: () {
        if (!ready.isCompleted) {
          ready.completeError(
            StateError('$name engine closed while waiting for readyok'),
          );
        }
      },
    );
    try {
      _send(commands);
      await ready.future.timeout(timeout);
    } finally {
      await subscription.cancel();
    }
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('$name: $message');
  }
}
