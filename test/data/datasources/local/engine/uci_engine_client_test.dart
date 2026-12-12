// test/data/datasources/local/engine/uci_engine_client_test.dart
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_engine_client.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_option.dart';
import 'fake_uci_process.dart';

const _startFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

void main() {
  late FakeUciProcess fake;
  late UciEngineClient client;
  var opened = 0;

  setUp(() async {
    opened = 0;
    fake = FakeUciProcess();
    client = UciEngineClient(
      name: 'Fake',
      open: () async {
        opened++;
        return fake;
      },
    );
    await client.start();
  });

  test('start opens the process once and runs the handshake', () async {
    await client.start();
    expect(opened, 1);
    expect(fake.sent.first, 'uci\nisready\n');
  });

  test('analyzeFully returns the bestmove with its score', () async {
    final future = client.analyzeFully(fen: _startFen, moveTimeMs: 100);
    await pumpEventQueue();

    fake.emit('info depth 5 multipv 1 score cp 31 pv e2e4 e7e5');
    fake.emit('bestmove e2e4 ponder e7e5');

    final result = await future;
    expect(result, isNotNull);
    expect(result!.bestMove.uciLine, 'e2e4');
    expect(result.bestMove.centipawns, 31);
    expect(client.isAnalyzing, isFalse);
  });

  test('analyze emits variants and closes at bestmove', () async {
    final emitted = <int>[];
    final done = Completer<void>();
    client
        .analyze(fen: _startFen, multiPV: 1, moveTimeMs: 100)
        .listen(
          (variants) => emitted.add(variants.length),
          onDone: done.complete,
        );
    await pumpEventQueue();

    fake.emit('info depth 5 multipv 1 score cp 31 pv e2e4 e7e5');
    fake.emit('bestmove e2e4');
    await done.future;

    expect(emitted, isNotEmpty);
    expect(emitted.every((count) => count > 0), isTrue);
  });

  test('waitForCompletion runs queued searches one after another', () async {
    final first = client.analyzeFully(fen: _startFen, waitForCompletion: true);
    final second = client.analyzeFully(fen: _startFen, waitForCompletion: true);
    await pumpEventQueue();
    expect(fake.goCount, 1);

    fake.emit('bestmove e2e4');
    await first;
    await pumpEventQueue();
    expect(fake.goCount, 2);

    fake.emit('bestmove d2d4');
    expect((await second)!.bestMove.uciLine, 'd2d4');
  });

  test('dispose sends quit and a later start opens a new process', () async {
    final closing = client.dispose();
    await closing;
    expect(fake.sent.last, 'quit\n');

    fake = FakeUciProcess();
    await client.start();
    expect(opened, 2);
  });

  test('nodes adds a node limit to the go command', () async {
    final future = client.analyzeFully(fen: _startFen, nodes: 1);
    await pumpEventQueue();
    expect(fake.lastGo, 'go nodes 1');

    fake.emit('bestmove e2e4');
    await future;
  });

  test('options are written before the position', () async {
    final future = client.analyzeFully(
      fen: _startFen,
      moveTimeMs: 100,
      options: const [UciOption('UCI_Elo', '1600')],
    );
    await pumpEventQueue();
    expect(fake.options, contains('setoption name UCI_Elo value 1600'));

    fake.emit('bestmove e2e4');
    await future;
  });

  test('restart opens a new process with the given init commands', () async {
    final first = fake;
    fake = FakeUciProcess();
    await client.restart(initCommands: 'setoption name X value 1\nisready\n');

    expect(opened, 2);
    expect(first.sent.last, 'quit\n');
    expect(fake.sent.first, 'setoption name X value 1\nisready\n');
  });

  test(
    'concurrent analyze calls serialize go commands and skip superseded ones',
    () async {
      const fen2 = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';
      const fen3 =
          'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2';

      final firstVariants = <int>[];
      final firstDone = Completer<void>();
      client
          .analyze(fen: _startFen, depth: 20)
          .listen(
            (v) => firstVariants.add(v.length),
            onDone: firstDone.complete,
          );
      await pumpEventQueue();
      expect(fake.goCount, 1);

      // Two newer analyze calls arrive while the first is still running.
      final secondDone = Completer<void>();
      client
          .analyze(fen: fen2, depth: 20)
          .listen((_) {}, onDone: secondDone.complete);

      final thirdVariants = <int>[];
      final thirdDone = Completer<void>();
      client
          .analyze(fen: fen3, depth: 20)
          .listen(
            (v) => thirdVariants.add(v.length),
            onDone: thirdDone.complete,
          );
      await pumpEventQueue();

      // First search has not finished yet, so neither fen2 nor fen3 sent `go`.
      expect(fake.goCount, 1);
      expect(fake.sent.last, 'stop\n');

      // Finish the first search; fen2 must be skipped and fen3 must run.
      fake.emit('bestmove e2e4');
      await firstDone.future;
      await secondDone.future;
      await pumpEventQueue();

      expect(fake.goCount, 2);
      expect(fake.sent.last, contains('position fen $fen3'));

      fake.emit('info depth 5 multipv 1 score cp 20 pv g1f3');
      fake.emit('bestmove g1f3');
      await thirdDone.future;

      expect(thirdVariants, isNotEmpty);
      expect(client.isAnalyzing, isFalse);
    },
  );

  test(
    'late cancellation of a superseded analyze does not stop the newer search',
    () async {
      const fen2 = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';

      final sub1 = client.analyze(fen: _startFen, depth: 20).listen((_) {});
      await pumpEventQueue();
      expect(fake.goCount, 1);

      final fen2Variants = <int>[];
      final fen2Done = Completer<void>();
      final sub2 = client
          .analyze(fen: fen2, depth: 20)
          .listen((v) => fen2Variants.add(v.length), onDone: fen2Done.complete);
      await pumpEventQueue();

      // Finish first search so fen2 starts.
      fake.emit('bestmove e2e4');
      await pumpEventQueue();
      expect(fake.goCount, 2);

      final sentCountAfterGo2 = fake.sent.length;
      // Late cancel (simulating Riverpod onDispose of the old EngineNotifier).
      await sub1.cancel();
      await pumpEventQueue();

      // Must NOT have sent `stop` to fen2.
      expect(fake.sent.length, sentCountAfterGo2);

      fake.emit('info depth 4 multipv 1 score cp -15 pv e7e5');
      fake.emit('bestmove e7e5');
      await fen2Done.future;
      await sub2.cancel();

      expect(fen2Variants, isNotEmpty);
      expect(client.isAnalyzing, isFalse);
    },
  );

  test(
    'cancelling an active analyze stops the engine and frees it for the next',
    () async {
      const fen2 = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';

      final sub1 = client.analyze(fen: _startFen, depth: 20).listen((_) {});
      await pumpEventQueue();
      expect(fake.goCount, 1);

      await sub1.cancel();
      await pumpEventQueue();
      expect(fake.sent.last, 'stop\n');

      // Engine finishes old search.
      fake.emit('bestmove e2e4');
      await client.waitForIdle();
      expect(client.isAnalyzing, isFalse);

      // Subsequent search on a new screen works normally.
      final fen2Variants = <int>[];
      final fen2Done = Completer<void>();
      final sub2 = client
          .analyze(fen: fen2, depth: 20)
          .listen((v) => fen2Variants.add(v.length), onDone: fen2Done.complete);
      await pumpEventQueue();
      expect(fake.goCount, 2);

      fake.emit('info depth 4 multipv 1 score cp -10 pv c7c5');
      fake.emit('bestmove c7c5');
      await fen2Done.future;
      await sub2.cancel();

      expect(fen2Variants, isNotEmpty);
    },
  );

  test(
    'superseded analyzeFully still waits for bestmove before next search starts',
    () async {
      const fen2 = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';

      final firstFuture = client.analyzeFully(fen: _startFen, moveTimeMs: 500);
      await pumpEventQueue();
      expect(fake.goCount, 1);

      final secondDone = Completer<void>();
      final secondVariants = <int>[];
      client
          .analyze(fen: fen2, depth: 20)
          .listen(
            (v) => secondVariants.add(v.length),
            onDone: secondDone.complete,
          );
      await pumpEventQueue();

      // Must not send second `go` before first emits `bestmove`.
      expect(fake.goCount, 1);

      fake.emit('bestmove e2e4');
      expect(await firstFuture, isNull);
      await pumpEventQueue();

      expect(fake.goCount, 2);
      fake.emit('info depth 3 multipv 1 score cp 0 pv e7e5');
      fake.emit('bestmove e7e5');
      await secondDone.future;
      expect(secondVariants, isNotEmpty);
    },
  );
}
