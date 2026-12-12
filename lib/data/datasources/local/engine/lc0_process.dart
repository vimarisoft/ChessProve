// lib/data/datasources/local/engine/lc0_process.dart
import 'dart:async';

import 'package:lc0/lc0.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_process.dart';

/// [UciProcess] over the `lc0` plugin.
///
/// Engine output goes through an own broadcast controller fed by `onStdout`,
/// so no line is lost and listeners can come and go freely. The plugin allows
/// one live engine, so [dispose] must finish before the next [open].
class Lc0Process implements UciProcess {
  Lc0Process._(this._engine, this._output);

  final Lc0 _engine;
  final StreamController<String> _output;

  /// Starts the engine; `create` completes once it answers `uciok`.
  static Future<Lc0Process> open({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final output = StreamController<String>.broadcast();
    try {
      final engine = await createWithTimeout(
        Lc0.create(onStdout: output.add),
        timeout,
        (engine) async => engine.dispose(),
      );
      return Lc0Process._(engine, output);
    } catch (_) {
      await output.close();
      rethrow;
    }
  }

  @override
  Stream<String> get lines => _output.stream;

  /// Writes one command per line; the plugin terminates each with a newline.
  @override
  void send(String commands) {
    for (final line in commands.split('\n')) {
      if (line.isNotEmpty) _engine.stdin = line;
    }
  }

  @override
  Future<void> dispose() async {
    await _engine.dispose();
    await _output.close();
  }
}
