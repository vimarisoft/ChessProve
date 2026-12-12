// test/presentation/habit_trainer/habit_engine_service_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:chess_prove/domain/repositories/engine_repository.dart';
import 'package:chess_prove/presentation/habit_trainer/habit_trainer_constants.dart';
import 'package:chess_prove/presentation/habit_trainer/opponent_move_outcome.dart';
import 'package:chess_prove/presentation/habit_trainer/services/habit_engine_service.dart';
import 'package:chess_prove/presentation/shared/engine/engine_repository_provider.dart';

const _start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

EngineVariant _variant(String fen, String uci, int cp, {int rank = 1}) =>
    EngineVariant(
      fen: fen,
      rank: rank,
      centipawns: cp,
      uciLine: uci,
      sanLine: uci,
    );

AnalysisFinalResult _result(String fen, String uci, int cp) =>
    AnalysisFinalResult(
      fen: fen,
      variants: [_variant(fen, uci, cp)],
      bestMove: _variant(fen, uci, cp),
    );

/// Engine that answers every search with the next scripted result (or throws
/// when it is a [StateError]) and records how it was called.
class FakeEngine implements EngineRepository {
  FakeEngine(this.type);

  final EngineType type;
  final results = <Object>[];
  final calls = <({String fen, EngineLevel? level, int? moveTimeMs})>[];
  var starts = 0;

  @override
  List<EngineLevel> get levels => const [];

  @override
  Future<void> start({EngineLevel? level}) async => starts++;

  @override
  Future<AnalysisFinalResult?> analyzeFully({
    required String fen,
    int multiPV = 1,
    int? depth,
    int? moveTimeMs,
    EngineLevel? level,
    bool waitForCompletion = false,
  }) async {
    calls.add((fen: fen, level: level, moveTimeMs: moveTimeMs));
    final next = results.removeAt(0);
    if (next is Error) throw next;
    return next as AnalysisFinalResult;
  }

  @override
  Stream<List<EngineVariant>> analyze({
    required String fen,
    int multiPV = 3,
    int? depth,
    int? moveTimeMs,
    EngineLevel? level,
    bool waitForCompletion = false,
  }) => const Stream.empty();

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}

  @override
  bool get isAnalyzing => false;

  @override
  Future<void> waitForIdle() async {}
}

void main() {
  late FakeEngine stockfish;
  late FakeEngine maia;
  late HabitEngineService service;

  setUp(() {
    stockfish = FakeEngine(EngineType.stockfish);
    maia = FakeEngine(EngineType.maia);
    final serviceProvider = Provider((ref) => HabitEngineService(ref));
    final container = ProviderContainer(
      overrides: [
        engineRepositoryProvider(
          EngineType.stockfish,
        ).overrideWithValue(stockfish),
        engineRepositoryProvider(EngineType.maia).overrideWithValue(maia),
      ],
    );
    addTearDown(container.dispose);
    // A listener keeps the auto-dispose provider, and its Ref, alive.
    container.listen(serviceProvider, (_, _) {});
    service = container.read(serviceProvider);
  });

  const maiaLevel = EngineLevel(
    id: 'maia-1100',
    label: 'Maia 1100',
    engine: EngineType.maia,
  );

  test('prepare starts the evaluator and the opponent engine', () async {
    await service.prepare(maiaLevel);

    expect(stockfish.starts, 1);
    expect(maia.starts, 1);
  });

  test(
    'scoreMove finds a move among the analyzed lines without searching',
    () async {
      final analysis = AnalysisFinalResult(
        fen: _start,
        variants: [
          _variant(_start, 'e2e4', 40),
          _variant(_start, 'd2d4', 10, rank: 2),
        ],
        bestMove: _variant(_start, 'e2e4', 40),
      );

      final score = await service.scoreMove(uci: 'd2d4', analysis: analysis);

      expect(score.evalBefore, 40);
      expect(score.evalAfter, 10);
      expect(stockfish.calls, isEmpty);
    },
  );

  test(
    'scoreMove searches the position after a move outside the lines',
    () async {
      final analysis = _result(_start, 'e2e4', 40);
      // Seen from the other side after 1.a3, so +30 there is -30 for the player.
      stockfish.results.add(
        _result(
          'rnbqkbnr/pppppppp/8/8/8/P7/1PPPPPPP/RNBQKBNR b KQkq - 0 1',
          'e7e5',
          30,
        ),
      );

      final score = await service.scoreMove(uci: 'a2a3', analysis: analysis);

      expect(score.evalBefore, 40);
      expect(score.evalAfter, -30);
      expect(
        stockfish.calls.single.moveTimeMs,
        kHabitEngineMoveTimeGuessEvalMs,
      );
    },
  );

  test('scoreMove falls back to a penalty when the search fails', () async {
    stockfish.results.add(StateError('engine died'));

    final score = await service.scoreMove(
      uci: 'a2a3',
      analysis: _result(_start, 'e2e4', 40),
    );

    expect(score.cpLoss, greaterThan(kMistakeThresholdCp));
    expect(score.isBlunder, isTrue);
  });

  test('evaluateBefore returns null instead of throwing', () async {
    stockfish.results.add(StateError('engine died'));

    expect(await service.evaluateBefore(_start), isNull);
  });

  test('analyzeOpponentReplies flips the turn before searching', () async {
    stockfish.results.add(_result(_start, 'e7e5', 0));

    await service.analyzeOpponentReplies(_start);

    expect(stockfish.calls.single.fen, contains(' b '));
  });

  test(
    'playOpponentMove asks the engine of the level and applies the move',
    () async {
      maia.results.add(_result(_start, 'e2e4', 0));

      final outcome = await service.playOpponentMove(
        fen: _start,
        history: [],
        level: maiaLevel,
      );

      expect(outcome, isA<NormalOutcome>());
      expect(maia.calls.single.level, maiaLevel);
      expect(stockfish.calls, isEmpty);
    },
  );
}
