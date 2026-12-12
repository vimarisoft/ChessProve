// lib/data/repositories/lco_engine_repository_impl.dart
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:chess_prove/data/datasources/local/engine/lc0_process.dart';
import 'package:chess_prove/data/datasources/local/engine/uci_engine_client.dart';
import 'package:chess_prove/domain/entities/engine_level.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:chess_prove/domain/repositories/engine_repository.dart';
import 'package:path_provider/path_provider.dart';
import 'package:synchronized/synchronized.dart';

/// [EngineRepository] backed by Lc0 with the Maia networks.
///
/// The UCI protocol is handled by [UciEngineClient]; this class owns the
/// levels and the networks behind them.
///
/// ## Levels
///
/// There is one level per Maia network (1100 to 1900), packaged as assets in
/// `assets/maia/`. Maia is trained to play without search, so every search is
/// `go nodes 1` and [analyze] ignores `depth` and `movetimeMs`. A null level
/// plays with the strongest network.
///
/// ## Switching networks
///
/// Lc0 reads its weights at start-up, so a level that needs another network
/// restarts the process with the new `WeightsFile`. The restart happens in
/// [start] or, if the level changes later, on the next search.
///
/// Create a single instance for the whole app: the plugin allows one live Lc0.
class Lc0EngineRepositoryImpl implements EngineRepository {
  /// [weightsPath] resolves the file of a network by rating; it defaults to
  /// copying the packaged asset to the documents directory.
  Lc0EngineRepositoryImpl({
    UciEngineClient? client,
    Future<String> Function(int rating)? weightsPath,
  }) : _client =
           client ??
           UciEngineClient(
             name: 'Lc0',
             open: Lc0Process.open,
             readyTimeout: const Duration(seconds: 15),
           ),
       _weightsPath = weightsPath ?? _extractWeights;

  final UciEngineClient _client;
  final Future<String> Function(int rating) _weightsPath;

  static const _ratings = [
    1100,
    1200,
    1300,
    1400,
    1500,
    1600,
    1700,
    1800,
    1900,
  ];
  static const _strongest = 1900;

  /// Rating of the network behind every level, weakest first.
  static final Map<EngineLevel, int> _ratingByLevel = {
    for (final rating in _ratings)
      EngineLevel(
        id: 'maia-$rating',
        label: rating == _strongest ? 'Maia $rating (👑)' : 'Maia $rating',
        engine: EngineType.maia,
      ): rating,
  };

  @override
  List<EngineLevel> get levels => _ratingByLevel.keys.toList(growable: false);

  /// Network rating for [level]; null means the strongest.
  int _ratingFor(EngineLevel? level) {
    if (level == null) return _strongest;
    return _ratingByLevel[level] ??
        (throw ArgumentError.value(level, 'level', 'Not a Maia level'));
  }

  // ---------------------------------------------------------------------------
  // Network loading
  // ---------------------------------------------------------------------------

  final _networkLock = Lock();

  /// Rating of the network the running process loaded; null when stopped.
  int? _loadedRating;

  /// Makes sure the running process uses the network of [rating], starting or
  /// restarting it when needed. Concurrent callers wait for each other.
  Future<void> _useNetwork(int rating) => _networkLock.synchronized(() async {
    if (_loadedRating == rating) return;

    final wasRunning = _loadedRating != null;
    _loadedRating = null;
    final initCommands =
        'setoption name WeightsFile value ${await _weightsPath(rating)}\n'
        'uci\nisready\n';
    if (wasRunning) {
      await _client.restart(initCommands: initCommands);
    } else {
      await _client.start(initCommands: initCommands);
    }
    _loadedRating = rating;
  });

  /// Copies the packaged network to the documents directory on first use; Lc0
  /// needs a file path to read it.
  static Future<String> _extractWeights(int rating) async {
    final dir = await getApplicationDocumentsDirectory();
    final path = '${dir.path}/maia-$rating.pb.gz';
    if (!await File(path).exists()) {
      final data = await rootBundle.load('assets/maia-$rating.pb.gz');
      await File(path).writeAsBytes(data.buffer.asUint8List());
    }
    return path;
  }

  // ---------------------------------------------------------------------------
  // EngineRepository
  // ---------------------------------------------------------------------------

  @override
  Future<void> start({EngineLevel? level}) => _useNetwork(_ratingFor(level));

  @override
  Future<void> dispose() async {
    await _client.dispose();
    _loadedRating = null;
  }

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
  }) async* {
    await _useNetwork(_ratingFor(level));
    yield* _client.analyze(
      fen: fen,
      multiPV: multiPV,
      nodes: 1,
      waitForCompletion: waitForCompletion,
    );
  }

  @override
  Future<AnalysisFinalResult?> analyzeFully({
    required String fen,
    int multiPV = 1,
    int? depth,
    int? moveTimeMs,
    EngineLevel? level,
    bool waitForCompletion = false,
  }) async {
    await _useNetwork(_ratingFor(level));
    return _client.analyzeFully(
      fen: fen,
      multiPV: multiPV,
      nodes: 1,
      waitForCompletion: waitForCompletion,
    );
  }
}
