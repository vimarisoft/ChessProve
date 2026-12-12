// lib/presentation/shared/engine/engine_notifier.dart
import 'dart:async';

import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/engine/engine_repository_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'engine_state.dart';

part 'engine_notifier.g.dart';

// -----------------------------------------------------------------------------
// ENGINE NOTIFIER
// -----------------------------------------------------------------------------

/// Manages analysis state for a single chess position (FEN).
///
/// ## Family pattern
/// This notifier is a Riverpod *family*: each unique FEN string gets its own
/// independent instance. When the user navigates to a new position, the
/// previous instance is disposed (cancelling any ongoing analysis) and a fresh
/// one is created for the new FEN.
///
/// ## Global enable/disable toggle
/// Whether the engine panel is switched on or off is stored in
/// [engineEnabledProvider], a global provider that is independent of any
/// specific FEN. This means the user's on/off preference survives position
/// changes: if the engine is enabled when the user moves to a new position,
/// analysis starts automatically for that position too.
///
/// ## Engine access pattern
/// The panel always analyses with the Stockfish repository from
/// [engineRepositoryProvider]. Every async gap is guarded with a `ref.mounted`
/// check: the guard runs on *this* notifier's `Ref`, which is alive for as
/// long as the family instance exists.
///
/// ## Async gap safety
/// [_startAnalysis] awaits `start()` of the Stockfish repository. After every
/// `await` we check `ref.mounted` before touching `state`. If the notifier
/// was disposed while waiting (e.g. the user navigated away), we return
/// immediately without writing to a dead state.
///
/// ## Stockfish singleton
/// This notifier never calls `engine.dispose()`: the repository lives as long
/// as its provider. It only calls:
/// - `engine.start()` — idempotent, so it is cheap when already running.
/// - `engine.analyze(...)` — to start receiving evaluation lines.
/// - `engine.stop()` — to send the UCI `stop` command (does not kill the
///   process, just ends the current search).
@riverpod
class EngineNotifier extends _$EngineNotifier {
  // ---------------------------------------------------------------------------
  // Private fields
  // ---------------------------------------------------------------------------

  /// Active stream subscription receiving evaluation variants from the engine.
  /// Cancelled on dispose or when the user toggles the engine off.
  StreamSubscription<List<EngineVariant>>? _sub;

  /// Incremented on every start, stop, or dispose so stale async
  /// continuations after `await engine.start()` cannot start a search.
  int _startToken = 0;

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  /// Initializes the notifier for the given [fen].
  ///
  /// Registers a dispose callback that cancels the stream subscription (which
  /// stops the engine only if this search is still active and has not been
  /// superseded). Then, if the global enable toggle is on, schedules analysis
  /// via a microtask so that `build` can return synchronously.
  @override
  EngineState build(String fen) {
    // Cancel subscription when this instance is disposed. The stream's
    // onCancel handler in UciEngineClient sends `stop` only if this search
    // is still the active one, so a late disposal never interrupts a newer
    // position's analysis.
    ref.onDispose(() {
      _startToken++;
      _sub?.cancel();
      _sub = null;
    });
    // 🔥 Listen for changes on the global on/off switch
    ref.listen(engineEnabledProvider, (previous, next) {
      if (next) {
        _startAnalysis(); // always start (cancelling whatever was running)
      } else {
        _stopAnalysis();
      }
    });
    // Handle the initial state WITHOUT modifying another provider during build
    if (ref.read(engineEnabledProvider)) {
      scheduleMicrotask(() {
        if (ref.mounted && ref.read(engineEnabledProvider)) {
          _startAnalysis();
        }
      });
      return const EngineState(status: EngineStatus.starting);
    }

    return const EngineState();
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  /// Starts engine analysis for the current [fen].
  ///
  /// ### Flow
  /// 1. Set status to `starting` so the UI can show a loading indicator.
  /// 2. Await `start()` of the Stockfish repository — immediate when the
  ///    engine is already running; a failed start is retried once.
  /// 3. Check `ref.mounted` and [_startToken] after the await. If the notifier
  ///    was disposed, stopped, or restarted while waiting, bail out cleanly.
  /// 4. Subscribe to `analyze` and forward variants to state.
  Future<void> _startAnalysis() async {
    final myToken = ++_startToken;
    _sub?.cancel();
    _sub = null;

    if (!ref.mounted || !ref.read(engineEnabledProvider)) return;

    // Transition to the "starting" status so the panel shows a spinner.
    state = state.copyWith(status: EngineStatus.starting, variants: []);
    final engine = ref.read(engineRepositoryProvider(EngineType.stockfish));
    try {
      await engine.start();
    } catch (e) {
      try {
        // Try shutting down and restart.
        await engine.dispose();
        await engine.start();
      } catch (e) {
        // Engine failed to boot (e.g. unsupported platform). Surface the error.
        if (ref.mounted && myToken == _startToken) {
          state = state.copyWith(
            status: EngineStatus.error,
            error: 'Engine failed to start: $e',
          );
        }
        return;
      }
    }

    // Guard: if disposed, disabled, or superseded while awaiting start, bail out.
    if (!ref.mounted ||
        myToken != _startToken ||
        !ref.read(engineEnabledProvider)) {
      return;
    }

    // Transition to "analyzing" before subscribing so the UI updates promptly.
    state = state.copyWith(status: EngineStatus.analyzing);

    // Subscribe to the analysis stream. The engine sends periodic updates as
    // it searches deeper, and a final event when it reaches the target depth.
    _sub = engine
        .analyze(fen: fen, multiPV: 3, depth: 20)
        .listen(
          (variants) {
            if (ref.mounted && myToken == _startToken) {
              state = state.copyWith(variants: variants);
            }
          },
          onError: (Object e) {
            if (ref.mounted && myToken == _startToken) {
              state = state.copyWith(
                status: EngineStatus.error,
                error: e.toString(),
              );
            }
          },
          onDone: () {
            if (ref.mounted && myToken == _startToken) {
              state = state.copyWith(status: EngineStatus.ready);
            }
          },
        );
  }

  /// Stops ongoing analysis and resets state to idle.
  ///
  /// Cancels the stream subscription (which triggers `stop` on the engine via
  /// `onCancel` if this search is active). The engine process itself remains
  /// alive and ready for the next position.
  void _stopAnalysis() {
    _startToken++;
    _sub?.cancel();
    _sub = null;
    if (!ref.mounted) return;

    // Reset to the default idle state (switch visually off, no variants).
    state = const EngineState();
  }
}
