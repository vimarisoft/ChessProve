// test/data/repositories/lco_engine_repository_impl_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_engine_client.dart';
import 'package:chess_prove/data/repositories/lco_engine_repository_impl.dart';
import 'package:chess_prove/domain/entities/engine_level.dart';

import '../datasources/local/engine/fake_uci_process.dart';

const _startFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

void main() {
  late List<FakeUciProcess> processes;
  late Lc0EngineRepositoryImpl repository;

  setUp(() {
    processes = [];
    repository = Lc0EngineRepositoryImpl(
      client: UciEngineClient(
        name: 'Fake',
        open: () async {
          final process = FakeUciProcess();
          processes.add(process);
          return process;
        },
      ),
      weightsPath: (rating) async => '/weights/maia-$rating.pb.gz',
    );
  });

  /// Starts a search at [level] and returns the process that runs it; the
  /// search stays pending until `finish` is called.
  Future<({FakeUciProcess process, Future<void> Function() finish})>
  startSearch(EngineLevel level) async {
    final future = repository.analyzeFully(
      fen: _startFen,
      moveTimeMs: 500,
      depth: 12,
      level: level,
    );
    await pumpEventQueue();
    final process = processes.last;
    return (
      process: process,
      finish: () async {
        process.emit('bestmove e2e4');
        await future;
      },
    );
  }

  test('levels cover 1100 to 1900 and only the last one is tagged', () {
    final labels = repository.levels.map((level) => level.label).toList();

    expect(labels, hasLength(9));
    expect(labels.first, 'Maia 1100');
    expect(labels[1], 'Maia 1200');
    expect(labels.last, 'Maia 1900 (👑)');
  });

  test('start loads the network of the requested level', () async {
    await repository.start(level: repository.levels[4]);

    expect(processes, hasLength(1));
    expect(
      processes.single.sent.first,
      contains('WeightsFile value /weights/maia-1500.pb.gz'),
    );
  });

  test('every search is a single node whatever the time limits', () async {
    await repository.start(level: repository.levels.first);

    final search = await startSearch(repository.levels.first);
    expect(search.process.lastGo, 'go nodes 1');
    await search.finish();
  });

  test('the same level keeps the running process', () async {
    await repository.start(level: repository.levels.first);

    final search = await startSearch(repository.levels.first);
    await search.finish();

    expect(processes, hasLength(1));
  });

  test('another level restarts the process with its network', () async {
    await repository.start(level: repository.levels.first);

    final search = await startSearch(repository.levels[4]);

    expect(processes, hasLength(2));
    expect(
      search.process.sent.first,
      contains('WeightsFile value /weights/maia-1500.pb.gz'),
    );
    expect(search.process.lastGo, 'go nodes 1');
    await search.finish();
  });

  test('dispose forgets the network, so start opens a new process', () async {
    await repository.start(level: repository.levels.first);
    await repository.dispose();
    await repository.start(level: repository.levels.first);

    expect(processes, hasLength(2));
  });

  test('a level of another engine is rejected', () {
    const stockfish = EngineLevel(
      id: 'stockfish-1320',
      label: 'Stockfish 1320',
      engine: EngineType.stockfish,
    );

    expect(
      () => repository.analyzeFully(fen: _startFen, level: stockfish),
      throwsArgumentError,
    );
  });
}
