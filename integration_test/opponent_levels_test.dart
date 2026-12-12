// integration_test/opponent_levels_test.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/presentation/habit_trainer/services/habit_engine_service.dart';
import 'package:chess_prove/presentation/shared/engine/engine_repository_provider.dart';

final _serviceProvider = Provider((ref) => HabitEngineService(ref));

const _fen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

/// Longest wait for any single step; a hung engine fails here instead of
/// freezing the whole run.
const _stepTimeout = Duration(seconds: 30);

/// Exercises the trainer's real engine path on a device: the resident
/// Stockfish evaluator alternating with opponents of several levels, including
/// a Maia network change in the middle.
///
/// flutter test integration_test/opponent_levels_test.dart -d device-id
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<T> step<T>(String name, Future<T> action) async {
    debugPrint('LEVELS >> $name');
    final result = await action.timeout(_stepTimeout);
    debugPrint('LEVELS OK $name');
    return result;
  }

  testWidgets('evaluator and opponents alternate across levels', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final levels = container.read(opponentLevelsProvider);
    final maiaLow = levels.firstWhere((l) => l.engine == EngineType.maia);
    final maiaMid = levels
        .where((l) => l.engine == EngineType.maia)
        .toList()[4];
    final stockfishLow = levels.firstWhere(
      (l) => l.engine == EngineType.stockfish,
    );
    debugPrint('LEVELS available: ${levels.map((l) => l.label).join(', ')}');

    // A listener keeps the auto-dispose provider, and its Ref, alive.
    container.listen(_serviceProvider, (_, _) {});
    final service = container.read(_serviceProvider);
    await step('prepare engines (Maia low)', service.prepare(maiaLow));

    for (var round = 1; round <= 3; round++) {
      final eval = await step(
        'round $round: evaluator',
        service.analyzePosition(_fen),
      );
      final move = await step(
        'round $round: ${maiaLow.label}',
        service.playOpponentMove(fen: _fen, history: [], level: maiaLow),
      );
      debugPrint(
        'LEVELS round $round: eval=${eval.posCentipawns}cp '
        'maia=${move.history.last.uci}',
      );
    }

    final changed = await step(
      'network change: ${maiaMid.label}',
      service.playOpponentMove(fen: _fen, history: [], level: maiaMid),
    );
    debugPrint('LEVELS ${maiaMid.label}: ${changed.history.last.uci}');

    final limited = await step(
      'limited Stockfish: ${stockfishLow.label}',
      service.playOpponentMove(fen: _fen, history: [], level: stockfishLow),
    );
    debugPrint('LEVELS ${stockfishLow.label}: ${limited.history.last.uci}');

    // Full strength must still work right after a limited search.
    await step('evaluator after limited level', service.analyzePosition(_fen));

    // Best effort: a hung shutdown must not hide the result above.
    container.invalidate(engineRepositoryProvider);
  });
}
