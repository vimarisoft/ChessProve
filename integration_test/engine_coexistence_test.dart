// integration_test/engine_coexistence_test.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:chess_prove/data/repositories/lco_engine_repository_impl.dart';
import 'package:chess_prove/data/repositories/stockfish_engine_repository_impl.dart';
import 'package:chess_prove/domain/repositories/engine_repository.dart';

const _fen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

/// Longest wait for any single step; a hung engine fails here instead of
/// freezing the whole run.
const _stepTimeout = Duration(seconds: 20);

/// Checks that Stockfish and Lc0 can be alive at the same time and keep
/// answering when used alternately. Run it on a device or emulator:
///
/// flutter test integration_test/engine_coexistence_test.dart -d %device-id%
///
/// The log shows the last step that completed, so a hang points at the
/// operation that blocks.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<T> step<T>(String name, Future<T> action) async {
    debugPrint('COEXISTENCE >> $name');
    final result = await action.timeout(_stepTimeout);
    debugPrint('COEXISTENCE OK $name');
    return result;
  }

  Future<String> bestMove(EngineRepository engine) async {
    final result = await engine.analyzeFully(fen: _fen, moveTimeMs: 500);
    expect(result, isNotNull);
    return result!.bestMove.uciLine;
  }

  testWidgets('Stockfish and Lc0 alive together and used alternately', (
    tester,
  ) async {
    final stockfish = StockfishEngineRepositoryImpl();
    final maia = Lc0EngineRepositoryImpl();

    await step('start Stockfish', stockfish.start());
    await step('start Lc0 (Stockfish still alive)', maia.start());

    for (var round = 1; round <= 3; round++) {
      final sf = await step(
        'round $round: Stockfish move',
        bestMove(stockfish),
      );
      final lc = await step('round $round: Lc0 move', bestMove(maia));
      debugPrint('COEXISTENCE moves round $round: stockfish=$sf lc0=$lc');
    }

    // Best effort: a hung shutdown must not hide the result above.
    for (final engine in [stockfish, maia]) {
      try {
        await engine.dispose().timeout(_stepTimeout);
      } catch (_) {}
    }
  });
}
