// lib/data/repositories/stockfish_engine_repository_impl.dart
import 'package:chess_prove/data/datasources/local/engine/stockfish_process.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_engine_client.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_option.dart';
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:chess_prove/domain/repositories/engine_repository.dart';

/// [EngineRepository] backed by Stockfish.
///
/// The UCI protocol is handled by [UciEngineClient]; this class selects the
/// Stockfish process, lists the playing levels and forwards the contract.
///
/// ## Levels
///
/// Limited levels use `UCI_LimitStrength` with `UCI_Elo` (1320 to 3190, a
/// scale calibrated at long time controls, so short searches play a little
/// weaker). The best level plays at full strength. UCI options persist inside
/// the engine, so every call sends the complete set for its level.
///
/// Create a single instance for the whole app.
class StockfishEngineRepositoryImpl implements EngineRepository {
  StockfishEngineRepositoryImpl({UciEngineClient? client})
    : _client =
          client ??
          UciEngineClient(name: 'Stockfish', open: StockfishProcess.open);

  final UciEngineClient _client;

  static const _elos = [1320, 1600, 1900, 2200, 2500, 2800, 3190];

  static const _bestLevel = EngineLevel(
    id: 'stockfish-best',
    label: 'Stockfish (👑)',
    engine: EngineType.stockfish,
  );

  static const _bestOptions = [
    UciOption('UCI_LimitStrength', 'false'),
    UciOption('Skill Level', '20'),
  ];

  /// Options of every level, in the order the levels are listed.
  static final Map<EngineLevel, List<UciOption>> _optionsByLevel = {
    for (final elo in _elos)
      EngineLevel(
        id: 'stockfish-$elo',
        label: 'Stockfish $elo',
        engine: EngineType.stockfish,
      ): [
        const UciOption('UCI_LimitStrength', 'true'),
        UciOption('UCI_Elo', '$elo'),
        const UciOption('Skill Level', '20'),
      ],
    _bestLevel: _bestOptions,
  };

  @override
  List<EngineLevel> get levels => _optionsByLevel.keys.toList(growable: false);

  /// Options for [level]; null means the best level.
  List<UciOption> _optionsFor(EngineLevel? level) {
    if (level == null) return _bestOptions;
    return _optionsByLevel[level] ??
        (throw ArgumentError.value(level, 'level', 'Not a Stockfish level'));
  }

  @override
  Future<void> start({EngineLevel? level}) => _client.start();

  @override
  Future<void> dispose() => _client.dispose();

  @override
  Future<void> stop() => _client.stop();

  @override
  bool get isAnalyzing => _client.isAnalyzing;

  @override
  Future<void> waitForIdle() => _client.waitForIdle();

  @override
  Stream<List<EngineVariant>> analyze({
    required String fen,
    int multiPV = 3,
    int? depth,
    int? moveTimeMs,
    EngineLevel? level,
    bool waitForCompletion = false,
  }) => _client.analyze(
    fen: fen,
    multiPV: multiPV,
    depth: depth,
    moveTimeMs: moveTimeMs,
    options: _optionsFor(level),
    waitForCompletion: waitForCompletion,
  );

  @override
  Future<AnalysisFinalResult?> analyzeFully({
    required String fen,
    int multiPV = 1,
    int? depth,
    int? moveTimeMs,
    EngineLevel? level,
    bool waitForCompletion = false,
  }) => _client.analyzeFully(
    fen: fen,
    multiPV: multiPV,
    depth: depth,
    moveTimeMs: moveTimeMs,
    options: _optionsFor(level),
    waitForCompletion: waitForCompletion,
  );
}
