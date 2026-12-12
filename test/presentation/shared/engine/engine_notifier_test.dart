// test/presentation/shared/engine/engine_notifier_test.dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_engine_client.dart';
import 'package:chess_prove/data/repositories/stockfish_engine_repository_impl.dart';
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/engine/engine_notifier.dart';
import 'package:chess_prove/presentation/shared/engine/engine_repository_provider.dart';
import 'package:chess_prove/presentation/shared/engine/engine_state.dart';

import '../../../data/datasources/local/engine/fake_uci_process.dart';

const _fen1 = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
const _fen2 = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';

void main() {
  late FakeUciProcess fake;
  late StockfishEngineRepositoryImpl repo;
  late ProviderContainer container;

  setUp(() {
    fake = FakeUciProcess();
    repo = StockfishEngineRepositoryImpl(
      client: UciEngineClient(name: 'Fake', open: () async => fake),
    );
    container = ProviderContainer(
      overrides: [
        engineRepositoryProvider(EngineType.stockfish).overrideWithValue(repo),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
  });

  test(
    'switching FEN with engine enabled analyzes the new FEN without stopping it',
    () async {
      container.read(engineEnabledProvider.notifier).enable();

      final sub1 = container.listen(engineProvider(_fen1), (_, _) {});
      await pumpEventQueue();
      expect(fake.goCount, 1);

      // Navigate to fen2 while fen1 is still analyzing, then dispose fen1.
      final sub2 = container.listen(engineProvider(_fen2), (_, _) {});
      sub1.close();
      await pumpEventQueue();

      // Finish fen1's stopped search so fen2 starts.
      fake.emit('bestmove e2e4');
      await pumpEventQueue();
      expect(fake.goCount, 2);

      // Emit analysis for fen2.
      fake.emit('info depth 4 multipv 1 score cp -20 pv e7e5');
      await pumpEventQueue();

      final state2 = sub2.read();
      expect(state2.status, EngineStatus.analyzing);
      expect(state2.variants, isNotEmpty);

      fake.emit('bestmove e7e5');
      await pumpEventQueue();
      expect(sub2.read().status, EngineStatus.ready);
      expect(sub2.read().variants, isNotEmpty);

      sub2.close();
      await pumpEventQueue();
      fake.emit('bestmove (none)');
      await repo.waitForIdle();
    },
  );

  test(
    'disabling engine while start is pending prevents analyze from starting',
    () async {
      final startGate = Completer<void>();
      final delayedRepo = StockfishEngineRepositoryImpl(
        client: UciEngineClient(
          name: 'Delayed',
          open: () async {
            await startGate.future;
            return fake;
          },
        ),
      );
      final localContainer = ProviderContainer(
        overrides: [
          engineRepositoryProvider(
            EngineType.stockfish,
          ).overrideWithValue(delayedRepo),
        ],
      );
      addTearDown(localContainer.dispose);

      localContainer.read(engineEnabledProvider.notifier).enable();
      final sub = localContainer.listen(engineProvider(_fen1), (_, _) {});
      await pumpEventQueue();
      expect(sub.read().status, EngineStatus.starting);

      // User disables engine before `start()` completes.
      localContainer.read(engineEnabledProvider.notifier).disable();
      startGate.complete();
      await pumpEventQueue();

      expect(sub.read().status, EngineStatus.idle);
      expect(fake.goCount, 0);
      sub.close();
    },
  );
}
