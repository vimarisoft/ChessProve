/// Low-level HTTP client for the Lichess REST API and the Lichess opening
/// explorer API.
///
/// This class is the only place in the codebase that knows about [Dio],
/// HTTP headers, and Lichess-specific URL paths. All other
/// layers interact with Lichess exclusively through the [LichessApiRepository]
/// abstraction.
///
/// ## Endpoints used
///
/// | Method              | Base URL                        | Path                    |
/// |---------------------|---------------------------------|-------------------------|
/// | [getUserGamesNdjson] | `https://lichess.org`           | `/api/games/user/{username}` |
/// | [getOpeningStats]   | `https://explorer.lichess.ovh`  | `/lichess`              |
///
/// ## Error handling
///
/// Both methods translate low-level HTTP errors into domain exceptions:
/// - HTTP 429 → [RateLimitException] (includes `Retry-After` if present).
/// - Any other non-2xx → [ApiException] with the status code.
/// - [DioException] (network failure, timeout) → [ApiException].
library;

// cSpell:ignore analysed
import 'package:chess_prove/core/constants/app_info.dart';
import 'package:dio/dio.dart';

import 'package:chess_prove/core/constants/secrets.dart';
import 'package:flutter/foundation.dart';

// ---------------------------------------------------------------------------
// Domain exceptions
// ---------------------------------------------------------------------------

/// Thrown when the Lichess API returns HTTP 429 Too Many Requests.
///
/// Callers should wait at least a full minute before issuing another request.
class RateLimitException implements Exception {
  /// Suggested wait time parsed from the `Retry-After` response header.

  @override
  String toString() =>
      'Lichess request limit reached. Wait a minute before trying again.';
}

class NotFoundException implements Exception {
  const NotFoundException();
  @override
  String toString() => 'Not found Exception (404)';
}

/// Thrown locally by [LichessApiClient] — without making an HTTP call —
/// when the caller retries an endpoint less than a minute after it last
/// received a 429 from Lichess. The UI shows a localized message built from
/// [remaining].
class NotWaitedAFullMinuteBeforeRetry implements Exception {
  /// How much longer the caller must wait before retrying.
  final Duration remaining;

  const NotWaitedAFullMinuteBeforeRetry(this.remaining);

  @override
  String toString() =>
      'Wait ${remaining.inSeconds} more seconds before trying again.';
}

/// Thrown for any non-429 HTTP error or network failure while communicating
/// with the Lichess API or the opening explorer.
class ApiException implements Exception {
  /// HTTP status code, if available. Null for network-level failures.
  final int? statusCode;

  /// Human-readable description of what went wrong.
  final String message;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => 'ApiException(${statusCode ?? "no status"}): $message';
}

// ---------------------------------------------------------------------------
// LichessApiClient
// ---------------------------------------------------------------------------

class LichessApiClient {
  // -------------------------------------------------------------------------
  // Dependencies
  // -------------------------------------------------------------------------

  /// Pre-configured [Dio] instance pointing at `https://lichess.org`.
  ///
  /// The base URL, default headers (Accept, Authorization), and timeout
  /// settings are expected to be configured by the provider that creates this
  /// client. This class adds only per-request options on top.
  final Dio dio;

  // -------------------------------------------------------------------------
  // Per-endpoint throttles
  // -------------------------------------------------------------------------

  /// Throttle state for [getUserGames]. Independent from [_openingStatsThrottle]
  /// because Lichess rate-limits each endpoint separately.
  final _userGamesThrottle = _CallThrottle(
    initialInterval: const Duration(milliseconds: 100),
    maxInterval: const Duration(seconds: 60),
  );

  /// Throttle state for [getOpeningStats].
  final _openingStatsThrottle = _CallThrottle(
    initialInterval: const Duration(milliseconds: 2500),
    maxInterval: const Duration(seconds: 60),
  );
  // -------------------------------------------------------------------------
  // Constructor
  // -------------------------------------------------------------------------

  LichessApiClient({required this.dio}) {
    debugPrint(
      '**********************************+[LichessApiClient ${identityHashCode(this)}] constructed\n${StackTrace.current}',
    );
  }

  // -------------------------------------------------------------------------
  // Games endpoint
  // -------------------------------------------------------------------------

  /// Fetches the games of [username] from `GET /api/games/user/{username}`
  /// and returns the raw NDJSON body, one game per line. Parsing is left to
  /// the caller so it can run off the UI thread.
  ///
  /// - [max] — maximum number of games (`max`).
  /// - [since] / [until] — inclusive bounds in milliseconds since epoch.
  /// - [ascending] — `true` → `sort=dateAsc` (scans forward from [since]);
  ///   `false` → `sort=dateDesc` (scans backwards from [until]).
  /// - [includePgn] — also requests the PGN text (`pgnInJson`, `literate`).
  ///   Off by default: it is large and the app does not use it.
  ///
  /// Moves, clocks, opening, evals and division are always requested.
  ///
  /// Throws [RateLimitException], [NotFoundException] or [ApiException].
  Future<String> getUserGamesNdjson(
    String username, {
    int? max,
    int? since,
    int? until,
    bool ascending = false,
    bool includePgn = false,
  }) async {
    await _userGamesThrottle.beforeCall();
    final queryParams = <String, dynamic>{
      'moves': true,
      'clocks': true,
      'opening': true,
      'analysed': true,
      'evals': true,
      'accuracy': true,
      'division': true,
      'lastFen': true,
      'sort': ascending ? 'dateAsc' : 'dateDesc',
      if (includePgn) ...{'pgnInJson': true, 'literate': true},
      'max': ?max,
      'since': ?since,
      'until': ?until,
    };

    try {
      final response = await dio.get(
        '/api/games/user/$username',
        queryParameters: queryParams,
        options: Options(
          responseType: ResponseType.plain,
          headers: {'Accept': 'application/x-ndjson'},
        ),
      );

      return response.data.toString();
    } on DioException catch (e) {
      if (e.response?.statusCode == 429) {
        _userGamesThrottle.onRateLimited();
        throw RateLimitException();
      } else if (e.response?.statusCode == 404) {
        throw NotFoundException();
      }
      throw ApiException(
        'Network error: ${e.message}',
        statusCode: e.response?.statusCode,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Opening explorer endpoint
  // -------------------------------------------------------------------------

  /// Calls `GET https://explorer.lichess.ovh/lichess` to retrieve opening
  /// explorer statistics for the given [fen] position.
  ///
  /// Returns the raw JSON response map. Parsing into [OpeningMoveStat] entities
  /// is handled by the repository implementation to keep this client free of
  /// domain model knowledge.
  ///
  /// ### Parameters
  ///
  /// - [fen]     Position to query (required).
  /// - [speed]   Optional time-control filter (e.g. `'blitz'`, `'rapid'`).
  /// - [ratings] Optional rating buckets (e.g. `['1600', '1800', '2000']`).
  /// - [since]   Optional lower bound as `'YYYY-MM'` string.
  ///
  /// Throws [RateLimitException] or [ApiException] on failure.
  Future<Map<String, dynamic>> getOpeningStats({
    required String fen,
    String? speed,
    List<String>? ratings,
    String? since,
  }) async {
    debugPrint(
      '[LichessApiClient ${identityHashCode(this)}] getOpeningStats called, fen=$fen',
    );

    await _openingStatsThrottle.beforeCall();
    final params = <String, dynamic>{
      'variant': 'standard',
      'fen': fen,
      'recentGames': 0,
      'topGames': 0,
      'play': '',
    };

    if (speed != null) params['speeds'] = speed;
    if (ratings != null && ratings.isNotEmpty) {
      params['ratings'] = ratings.join(',');
    }
    if (since != null) params['since'] = since;

    try {
      final response = await _explorerDio.get<Map<String, dynamic>>(
        '/lichess',
        queryParameters: params,
        options: Options(responseType: ResponseType.json),
      );

      if (response.statusCode != 200 || response.data == null) {
        throw ApiException(
          'Opening explorer error: status ${response.statusCode}',
          statusCode: response.statusCode,
        );
      }

      return response.data!;
    } on DioException catch (e) {
      debugPrint('response error headers ${e.response?.headers}');
      debugPrint('response error data ${e.response?.data}');
      debugPrint('response error  message ${e.response?.statusMessage}');
      debugPrint('response error   $e.{response}');
      if (e.response?.statusCode == 429) {
        _openingStatsThrottle.onRateLimited();
        throw RateLimitException();
      }
      throw ApiException(
        'Opening stats API network error: ${e.message}',
        statusCode: e.response?.statusCode,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Static Dio instance for the opening explorer
  // -------------------------------------------------------------------------

  /// Dedicated [Dio] instance for `explorer.lichess.ovh`.
  ///
  /// Kept separate from the main [dio] instance because the explorer API has
  /// a different base URL and may require different timeout or auth settings.
  static final _explorerDio = Dio(
    BaseOptions(
      baseUrl: 'https://explorer.lichess.ovh',
      headers: {
        'Accept': 'application/json',
        'User-Agent': kUserAgent,
        if (apiToken.isNotEmpty) 'Authorization': 'Bearer $apiToken',
      },
    ),
  );
}
// ---------------------------------------------------------------------------
// Per-endpoint call throttling
// ---------------------------------------------------------------------------

/// Tracks call timing for a single Lichess endpoint and enforces two rules:
///
/// 1. **Spacing** — waits transparently (no exception) before each call so
///    that consecutive requests are never closer together than
///    [currentInterval]. This keeps normal usage (e.g. the opening trainer
///    querying one position at a time) under the radar.
/// 2. **Cooldown after a 429** — once Lichess has rate-limited this endpoint,
///    any call attempted within 60 seconds throws
///    [NotWaitedAFullMinuteBeforeRetry] immediately, without hitting the
///    network again.
///
/// Each [LichessApiClient] endpoint gets its own instance, since Lichess
/// appears to rate-limit per endpoint rather than globally.
class _CallThrottle {
  _CallThrottle({required Duration initialInterval, required this.maxInterval})
    : currentInterval = initialInterval;

  /// Minimum time to wait between consecutive calls. Doubles (capped at
  /// [maxInterval]) every time this endpoint receives a 429.
  Duration currentInterval;

  /// Upper bound for [currentInterval] growth.
  final Duration maxInterval;

  /// How long the mandatory cooldown lasts after a 429, per Lichess'
  /// recommendation of waiting a full minute before resuming usage.
  static const _cooldownAfterRateLimit = Duration(seconds: 60);

  DateTime? _lastCallAt;
  DateTime? _lastRateLimitedAt;

  /// Call before issuing a request. Throws [NotWaitedAFullMinuteBeforeRetry]
  /// if still in cooldown from a previous 429; otherwise waits out any
  /// remaining spacing interval and returns normally.
  Future<void> beforeCall() async {
    final now = DateTime.now();
    debugPrint(
      '[_CallThrottle ${identityHashCode(this)}] beforeCall: '
      '_lastRateLimitedAt=$_lastRateLimitedAt, currentInterval=$currentInterval',
    );

    final rateLimitedAt = _lastRateLimitedAt;
    if (rateLimitedAt != null) {
      final sinceRateLimit = now.difference(rateLimitedAt);
      if (sinceRateLimit < _cooldownAfterRateLimit) {
        debugPrint(
          '[_CallThrottle ${identityHashCode(this)}] sinceRateLimit=$sinceRateLimit '
          '(cooldown=$_cooldownAfterRateLimit)',
        );
        throw NotWaitedAFullMinuteBeforeRetry(
          _cooldownAfterRateLimit - sinceRateLimit,
        );
      }
    }

    final lastCall = _lastCallAt;
    if (lastCall != null) {
      final sinceLastCall = now.difference(lastCall);
      if (sinceLastCall < currentInterval) {
        await Future.delayed(currentInterval - sinceLastCall);
      }
    }

    _lastCallAt = DateTime.now();
  }

  /// Call when a request to this endpoint comes back as a 429. Records the
  /// cooldown start and doubles [currentInterval] for future spacing.
  void onRateLimited() {
    _lastRateLimitedAt = DateTime.now();

    final doubled = currentInterval * 2;
    currentInterval = doubled > maxInterval ? maxInterval : doubled;
    debugPrint(
      '[_CallThrottle ${identityHashCode(this)}] onRateLimited called: '
      '_lastRateLimitedAt=$_lastRateLimitedAt, new currentInterval=$currentInterval',
    );
  }
}
