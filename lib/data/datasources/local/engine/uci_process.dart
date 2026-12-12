// lib/data/datasources/local/engine/uci_process.dart
import 'dart:async';

/// Minimal handle over a native UCI engine.
///
/// Commands are newline-terminated strings and may hold several lines.
abstract class UciProcess {
  /// Engine output, one line per event. Must be a broadcast stream.
  Stream<String> get lines;

  /// Writes [commands] to the engine's stdin.
  void send(String commands);

  /// Releases the native engine; completes once it has exited.
  Future<void> dispose();
}

/// Starts a native engine and completes once it is ready for commands.
typedef UciProcessFactory = Future<UciProcess> Function();

/// Awaits [creating] for at most [timeout].
///
/// An engine that finishes starting after the timeout is released with
/// [release], so it does not keep holding the plugin's single engine slot.
Future<T> createWithTimeout<T>(
  Future<T> creating,
  Duration timeout,
  Future<void> Function(T engine) release,
) async {
  try {
    return await creating.timeout(timeout);
  } on TimeoutException {
    unawaited(creating.then<void>(release, onError: (Object _) {}));
    rethrow;
  }
}
