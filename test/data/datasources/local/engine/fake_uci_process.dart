// test/data/datasources/local/engine/fake_uci_process.dart
import 'dart:async';

import 'package:chess_prove/data/datasources/local/engine/uci_process.dart';

/// In-memory engine: answers every `isready` and emits only what a test says.
class FakeUciProcess implements UciProcess {
  final _output = StreamController<String>.broadcast();

  /// Every command block written by the client, in order.
  final sent = <String>[];

  @override
  Stream<String> get lines => _output.stream;

  @override
  void send(String commands) {
    sent.add(commands);
    if (commands.contains('isready')) {
      scheduleMicrotask(() => _output.add('readyok'));
    }
  }

  void emit(String line) => _output.add(line);

  /// Number of `go` commands received so far.
  int get goCount => sent.where((c) => c.contains('\ngo')).length;

  /// The `go` line of the most recent search, or null if none was sent.
  String? get lastGo {
    for (final block in sent.reversed) {
      for (final line in block.split('\n')) {
        if (line.startsWith('go')) return line;
      }
    }
    return null;
  }

  /// Every `setoption` line received so far, in order.
  List<String> get options => [
    for (final block in sent)
      for (final line in block.split('\n'))
        if (line.startsWith('setoption')) line,
  ];

  @override
  Future<void> dispose() => _output.close();
}
