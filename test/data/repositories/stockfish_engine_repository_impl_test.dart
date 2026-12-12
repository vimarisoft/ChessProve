// test/data/repositories/stockfish_engine_repository_impl_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_engine_client.dart';
import 'package:chess_prove/data/repositories/stockfish_engine_repository_impl.dart';
import 'package:chess_prove/domain/entities/engine_level.dart';

import '../datasources/local/engine/fake_uci_process.dart';

const _startFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

void main() {
  late FakeUciProcess fake;
  late StockfishEngineRepositoryImpl repository;

  setUp(() async {
    fake = FakeUciProcess();
    repository = StockfishEngineRepositoryImpl(
      client: UciEngineClient(name: 'Fake', open: () async => fake),
    );
    await repository.start();
  });

  /// Runs one search at [level] and lets it finish.
  Future<void> search(EngineLevel? level) async {
    final future = repository.analyzeFully(
      fen: _startFen,
      moveTimeMs: 100,
      level: level,
    );
    await pumpEventQueue();
    fake.emit('bestmove e2e4');
    await future;
  }

  test('levels are unique, weakest first, and the last one is best', () {
    final levels = repository.levels;

    expect(levels.first.label, 'Stockfish 1320');
    expect(levels.last.label, 'Stockfish (👑)');
    expect(levels.map((level) => level.id).toSet(), hasLength(levels.length));
    expect(
      levels.every((level) => level.engine == EngineType.stockfish),
      isTrue,
    );
  });

  test('a limited level sends the complete option set', () async {
    await search(repository.levels.first);

    expect(
      fake.options,
      containsAll([
        'setoption name UCI_LimitStrength value true',
        'setoption name UCI_Elo value 1320',
        'setoption name Skill Level value 20',
      ]),
    );
  });

  test('no level restores full strength after a limited search', () async {
    await search(repository.levels.first);
    await search(null);

    expect(fake.options.last, 'setoption name Skill Level value 20');
    expect(
      fake.options,
      contains('setoption name UCI_LimitStrength value false'),
    );
  });

  test('a level of another engine is rejected', () {
    const maia = EngineLevel(
      id: 'maia-1100',
      label: 'Maia 1100',
      engine: EngineType.maia,
    );

    expect(
      () => repository.analyzeFully(fen: _startFen, level: maia),
      throwsArgumentError,
    );
  });
}
