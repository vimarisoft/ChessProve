// lib/data/datasources/local/engine/stockfish_process.dart
import 'dart:async';

import 'package:multistockfish/multistockfish.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_process.dart';

/// [UciProcess] over the `multistockfish` plugin, `light` flavor.
///
/// Engine output goes through an own broadcast controller fed by `onStdout`,
/// so no line is lost and listeners can come and go freely.
class StockfishProcess implements UciProcess {
  StockfishProcess._(this._engine, this._output);

  final Stockfish _engine;
  final StreamController<String> _output;

  /// Starts the engine; `create` completes once it is ready.
  static Future<StockfishProcess> open({
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final output = StreamController<String>.broadcast();
    try {
      final engine = await createWithTimeout(
        Stockfish.create(flavor: StockfishFlavor.light, onStdout: output.add),
        timeout,
        (engine) => engine.dispose(),
      );
      return StockfishProcess._(engine, output);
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
