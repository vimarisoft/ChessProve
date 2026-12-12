/// Concrete implementation of [LichessApiRepository].
///
/// This class lives in the *data* layer and bridges the domain's abstract
/// repository contract with the low-level [LichessApiClient] that owns the
/// HTTP connection. Its responsibilities are:
///
/// - Translate [LichessGamesQuery] value objects into the scalar parameters
///   expected by [LichessApiClient].
/// - Parse the NDJSON body returned by the client into typed domain entities
///   ([Game], [GameMove]), off the UI thread, and the opening explorer JSON
///   into [OpeningMoveStat].
/// - Forward opening-explorer calls unchanged to the client.
///
/// All HTTP-level concerns (headers, retries, error mapping) are handled
/// exclusively by [LichessApiClient]; this class does not touch [Dio] directly.
library;

import 'dart:convert';
import 'dart:isolate';

import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/domain/exceptions/import_exceptions.dart';
import 'package:flutter/foundation.dart';
import '../datasources/remote/lichess_api_client.dart' as client;
import '../../domain/repositories/lichess_api_repository.dart';

// ---------------------------------------------------------------------------
// LichessApiRepositoryImpl
// ---------------------------------------------------------------------------

class LichessApiRepositoryImpl implements LichessApiRepository {
  // -------------------------------------------------------------------------
  // Dependencies
  // -------------------------------------------------------------------------

  /// Low-level HTTP client responsible for all Lichess network calls.
  ///
  /// Injected via constructor so it can be replaced with a fake in tests
  /// without touching any network code.
  final client.LichessApiClient apiClient;

  // -------------------------------------------------------------------------
  // Constructor
  // -------------------------------------------------------------------------

  LichessApiRepositoryImpl({required this.apiClient});

  // -------------------------------------------------------------------------
  // LichessApiRepository — games
  // -------------------------------------------------------------------------

  /// Fetches games for [username] according to [query]; see
  /// [LichessGamesQuery] for how each factory maps to the Lichess `sort`,
  /// `since`, `until` and `max` parameters. The PGN is not requested.
  ///
  /// Decoding hundreds of games is CPU-heavy, so it runs in a background
  /// isolate; only the parsed entities travel back.
  @override
  Future<List<(Game, List<GameMove>)>> getUserGames(
    String username,
    LichessGamesQuery query,
  ) async {
    final body = await _translateErrors(
      () => apiClient.getUserGamesNdjson(
        username,
        max: query.max,
        since: query.sinceMs,
        until: query.untilMs,
        ascending: query.ascending,
      ),
    );
    return _parseInIsolate(body);
  }

  /// Parses [body] in a separate isolate. It lives outside the repository so
  /// the closure captures only [body] and never `this` or the HTTP client.
  Future<List<(Game, List<GameMove>)>> _parseInIsolate(String body) =>
      Isolate.run(() => parseGamesNdjson(body));

  // -------------------------------------------------------------------------
  // LichessApiRepository — opening explorer
  // -------------------------------------------------------------------------

  /// Retrieves opening move statistics for the given [fen] position by
  /// delegating to [LichessApiClient.getOpeningStats] and parsing the result
  /// into a list of [OpeningMoveStat] domain entities.
  @override
  Future<List<OpeningMoveStat>> getMovesForPosition({
    required String fen,
    String? speed,
    List<String>? ratings,
    String? since,
  }) async {
    final raw = await _translateErrors(
      () => apiClient.getOpeningStats(
        fen: fen,
        speed: speed,
        ratings: ratings,
        since: since,
      ),
    );

    return _parseOpeningResponse(
      json: raw,
      fen: fen,
      speed: speed,
      ratings: ratings,
      since: since,
    );
  }

  /// Alias for [getMovesForPosition], kept for backwards compatibility.
  @override
  Future<List<OpeningMoveStat>> getOpeningStats({
    required String fen,
    String? speed,
    List<String>? ratings,
    String? since,
  }) => getMovesForPosition(
    fen: fen,
    speed: speed,
    ratings: ratings,
    since: since,
  );
}

// ---------------------------------------------------------------------------
// Free functions — parsing helpers
// ---------------------------------------------------------------------------

/// Parses an NDJSON body (one Lichess game per line) into `(Game, moves)`
/// tuples. Blank and malformed lines are skipped so one bad game does not
/// abort the import. Top-level so it can run in a background isolate.
List<(Game, List<GameMove>)> parseGamesNdjson(String body) {
  debugPrint(body);
  final result = <(Game, List<GameMove>)>[];
  for (final line in LineSplitter.split(body)) {
    if (line.trim().isEmpty) continue;
    try {
      final json = jsonDecode(line) as Map<String, dynamic>;
      final game = Game.fromJson(json);
      result.add((game, parseMovesFromJson(json, game.id)));
    } catch (e) {
      debugPrint('[LichessApiRepositoryImpl] Skipping malformed game line: $e');
    }
  }
  return result;
}

/// Parses the move list and per-move analysis data from a raw Lichess game
/// JSON map into an ordered list of [GameMove] domain entities.
///
/// ### Field mapping
///
/// | Lichess JSON field  | [GameMove] field          | Notes                          |
/// |---------------------|---------------------------|--------------------------------|
/// | `moves` (string)    | `san`                     | Space-separated SAN tokens.    |
/// | `clocks[i]`         | `clockCentis`             | Centiseconds in the raw JSON.  |
/// | `analysis[i].eval`  | `evalAfter` / `evalBefore`| Centipawns, white-relative.    |
/// | `analysis[i].mate`  | `mateAfter` / `mateBefore`| Positive = white mating.       |
/// | `analysis[i].best`  | `best`                    | Best move in UCI notation.     |
/// | `analysis[i].variation` | `variation`           | Principal variation in SAN.    |
/// | `analysis[i].judgment` | `judgmentName/Comment` | Blunder/mistake classification.|
///
/// `fenBefore` is intentionally left `null` here; it is computed and filled in
/// by the use case after all moves have been saved, using [ChessUtils].
///
/// `evalBefore` and `evalBefore2` are derived by carrying forward the
/// `evalAfter` values from the previous two half-moves so that the blunder
/// detector can compare adjacent evaluations without additional queries.
List<GameMove> parseMovesFromJson(Map<String, dynamic> json, String gameId) {
  final movesStr = json['moves'] as String? ?? '';
  final clocks = json['clocks'] as List? ?? [];
  final analysis = json['analysis'] as List? ?? [];

  final moveList = movesStr.split(' ');
  final gameMoves = <GameMove>[];

  // Rolling evaluation state: carried forward to populate evalBefore fields
  // on the next half-move without requiring a second pass over the list.
  int? prevEval;
  int? prevEval2;
  int? prevEval3;
  int? prevMate;

  int? prevClockCentis = clocks.length > 1 ? clocks[1] : null;

  for (int i = 0; i < moveList.length; i++) {
    final san = moveList[i];

    // Move number (1-based) and half-move index within that move (0=white, 1=black).
    final moveNumber = (i ~/ 2) + 1;
    final halfMove = i % 2;

    final clockCentis = i < clocks.length ? clocks[i] as int? : null;
    final clockCentisOpponent = prevClockCentis;
    prevClockCentis = clockCentis;
    final analysisItem = i < analysis.length
        ? analysis[i] as Map<String, dynamic>?
        : null;

    // Extract per-move analysis fields when present.
    int? evalAfter;
    int? mateAfter;
    String? best;
    String? variation;
    String? judgmentName;
    String? judgmentComment;

    if (analysisItem != null) {
      evalAfter = analysisItem['eval'] as int?;
      mateAfter = analysisItem['mate'] as int?;
      best = analysisItem['best'] as String?;
      variation = analysisItem['variation'] as String?;

      final judgment = analysisItem['judgment'] as Map<String, dynamic>?;
      if (judgment != null) {
        judgmentName = judgment['name'] as String?;
        judgmentComment = judgment['comment'] as String?;
      }
    }
    final game = GameMove(
      gameId: gameId,
      moveNumber: moveNumber,
      halfMove: halfMove,
      san: san,
      // fenBefore is intentionally null; enriched later by the use case.
      fenBefore: null,
      evalBefore: prevEval,
      evalBefore2: prevEval2,
      evalBefore3: prevEval3,
      evalAfter: evalAfter,
      mateBefore: prevMate,
      mateAfter: mateAfter,
      clockCentis: clockCentis,
      clockCentisOpponent: clockCentisOpponent,
      best: best,
      variation: variation,
      judgmentName: judgmentName,
      judgmentComment: judgmentComment,
    );
    gameMoves.add(game);

    // Advance the rolling evaluation window for the next half-move.
    prevEval3 = prevEval2;
    prevEval2 = prevEval;
    prevEval = game.evalAfterWithMateAsCp;
    prevMate = mateAfter;
  }

  return gameMoves;
}

/// Parses the opening explorer JSON response into a list of [OpeningMoveStat]
/// domain entities.
///
/// The response contains:
/// - Global win/draw/loss counts for the queried position.
/// - A `moves` array with per-candidate-move statistics and optional opening
///   names for the resulting position.
///
/// [fen], [speed], [ratings], and [since] are passed through unchanged so that
/// each [OpeningMoveStat] records the filter context under which it was
/// retrieved, enabling cache invalidation and filtering in the local database.
List<OpeningMoveStat> _parseOpeningResponse({
  required Map<String, dynamic> json,
  required String fen,
  String? speed,
  List<String>? ratings,
  String? since,
}) {
  final globalWhite = json['white'] as int? ?? 0;
  final globalDraws = json['draws'] as int? ?? 0;
  final globalBlack = json['black'] as int? ?? 0;

  // Opening classification at the queried position level (may be absent for
  // non-standard or early positions not in the ECO database).
  final globalOpening = json['opening'] as Map<String, dynamic>?;
  final globalEco = globalOpening?['eco'] as String?;
  final globalName = globalOpening?['name'] as String?;

  final moves = json['moves'] as List<dynamic>? ?? [];
  final now = DateTime.now().toUtc();

  return moves.map((raw) {
    final m = raw as Map<String, dynamic>;

    // Each candidate move may have its own opening classification for the
    // position that results after the move is played.
    final moveOpening = m['opening'] as Map<String, dynamic>?;

    return OpeningMoveStat(
      fen: fen,
      globalWhite: globalWhite,
      globalDraws: globalDraws,
      globalBlack: globalBlack,
      globalEco: globalEco,
      globalName: globalName,
      moveUci: m['uci'] as String? ?? '',
      moveSan: m['san'] as String? ?? '',
      averageRating: m['averageRating'] as int? ?? 0,
      white: m['white'] as int? ?? 0,
      draws: m['draws'] as int? ?? 0,
      black: m['black'] as int? ?? 0,
      eco: moveOpening?['eco'] as String?,
      name: moveOpening?['name'] as String?,
      dateRetrieved: now,
      filterVariant: 'standard',
      filterSpeed: speed ?? '',
      filterRatings: ratings?.toString() ?? '',
      filterSince: since ?? '',
    );
  }).toList();
}

/// Runs [call] and rethrows the client's exceptions as domain exceptions.
Future<T> _translateErrors<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on client.RateLimitException {
    throw const RateLimitException();
  } on client.NotWaitedAFullMinuteBeforeRetry catch (e) {
    throw RateLimitException(retryAfter: e.remaining);
  } on client.NotFoundException {
    throw const NotFoundException();
  } on client.ApiException catch (e) {
    throw ApiException(e.message, statusCode: e.statusCode);
  }
}
