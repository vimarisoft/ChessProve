/// Abstract interface for all communication with the Lichess public REST API.
///
/// This repository encapsulates every network detail (HTTP headers, NDJSON
/// streaming, rate-limit handling, authentication tokens) so that the domain
/// layer remains completely ignorant of how data is fetched.
///
/// Concrete implementations live in the *data* layer and are injected via
/// Riverpod providers. Tests replace this interface with fakes or mocks.
///
/// ## Lichess API endpoints used
///
/// | Method                  | Endpoint                                    |
/// |-------------------------|---------------------------------------------|
/// | [getUserGames]          | `GET /api/games/user/{username}`            |
/// | [getMovesForPosition]   | `GET https://explorer.lichess.ovh/lichess`  |
/// | [getOpeningStats]       | alias for [getMovesForPosition]             |
///
/// ### `/api/games/user/{username}` query parameters
///
/// | Parameter | Type    | Description                                          |
/// |-----------|---------|------------------------------------------------------|
/// | `since`   | int(ms) | Return only games created **at or after** this time. |
/// | `until`   | int(ms) | Return only games created **at or before** this time.|
/// | `max`     | int     | Maximum number of games to return.                   |
/// | `sort`    | string  | `dateDesc` (default) or `dateAsc`.                   |
///
/// The endpoint streams NDJSON objects, one game per line. The concrete
/// implementation is responsible for consuming the stream and parsing each
/// line into domain entities.
library;

import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';

// ---------------------------------------------------------------------------
// LichessGamesQuery — value object for getUserGames filters
// ---------------------------------------------------------------------------

/// Encapsulates the optional filter parameters accepted by
/// [LichessApiRepository.getUserGames].
///
/// All fields are optional. Passing `null` for a field means "no constraint
/// on this dimension", which maps directly to omitting the corresponding query
/// parameter in the HTTP request.
///
/// Prefer the named factory constructors over the default constructor at call
/// sites — they make the intent of each import strategy explicit.
class LichessGamesQuery {
  // -------------------------------------------------------------------------
  // Fields
  // -------------------------------------------------------------------------

  /// Inclusive lower bound (Unix timestamp in milliseconds).
  ///
  /// Maps to the `since` query parameter. When non-null, only games whose
  /// `createdAt` is **≥ sinceMs** are returned.
  final int? sinceMs;

  /// Inclusive upper bound (Unix timestamp in milliseconds).
  ///
  /// Maps to the `until` query parameter. When non-null, only games whose
  /// `createdAt` is **≤ untilMs** are returned.
  final int? untilMs;

  /// Maximum number of games to return in this request.
  ///
  /// Maps to the `max` query parameter. When null, the Lichess API returns
  /// **all** games matching the other constraints, which may be very large.
  /// Always provide this when the result set is unbounded in production paths.
  final int? max;

  /// When `true`, games are returned oldest-first (`sort=dateAsc`).
  /// When `false` (the default), games are returned newest-first
  /// (`sort=dateDesc`).
  ///
  /// Maps to the `sort` query parameter.
  final bool ascending;

  // -------------------------------------------------------------------------
  // Constructor
  // -------------------------------------------------------------------------

  /// Creates a [LichessGamesQuery].
  ///
  /// All fields default to `null` / `false`, meaning "fetch the most-recent
  /// games with no date filter and no limit" — equivalent to calling the
  /// endpoint with no query parameters.
  const LichessGamesQuery({
    this.sinceMs,
    this.untilMs,
    this.max,
    this.ascending = false,
  });

  // -------------------------------------------------------------------------
  // Named factory constructors — one per import strategy
  // -------------------------------------------------------------------------

  /// Query for the [count] most-recent games. No date filtering.
  ///
  /// Used by [ImportMode.newer] when there are no local games yet: fetches
  /// the [count] latest games on the account using `sort=dateDesc`.
  factory LichessGamesQuery.mostRecent(int count) =>
      LichessGamesQuery(max: count, ascending: false);

  /// Query for the [count] games played immediately **after** [sinceMs],
  /// returned oldest-first.
  ///
  /// Used by [ImportMode.newer] when local data exists. Using `sort=dateAsc`
  /// together with `since` and `max` makes Lichess return the games *closest*
  /// to the anchor rather than the most-recent ones overall, so at most
  /// [count] games are fetched per call and no temporal gap can form.
  ///
  /// The anchor game itself may appear in the response (its `createdAt` equals
  /// [sinceMs]); deduplication in the use case handles this.
  factory LichessGamesQuery.after({required int sinceMs, required int count}) =>
      LichessGamesQuery(sinceMs: sinceMs, max: count, ascending: true);

  /// Query for the [count] games played immediately **before** [untilMs],
  /// i.e. the [count] games closest to [untilMs] in the past.
  ///
  /// Used by [ImportMode.older] when local data exists. Anchoring to
  /// `oldestStoredMs - 1` ensures the batch ends exactly where the existing
  /// data begins, leaving no gap.
  ///
  /// ### Why `ascending: false` (dateDesc)?
  ///
  /// With `sort=dateDesc` + `until` + `max`, Lichess starts scanning **from
  /// [untilMs] backwards** and returns the first [count] games it finds —
  /// exactly the ones immediately before the anchor.
  ///
  /// Using `sort=dateAsc` here would be wrong: Lichess would scan from the
  /// very beginning of the account's history up to [untilMs] and return the
  /// [count] **oldest** games of all time, leaving a gap between them and the
  /// local data.
  factory LichessGamesQuery.before({
    required int untilMs,
    required int count,
  }) => LichessGamesQuery(untilMs: untilMs, max: count, ascending: false);

  /// Query for the [count] oldest games on the account. No date filtering.
  ///
  /// Used by [ImportMode.older] when there are no local games yet: fetches
  /// the [count] oldest games using `sort=dateAsc`.
  factory LichessGamesQuery.oldest(int count) =>
      LichessGamesQuery(max: count, ascending: true);

  /// Query for all games within the closed date interval [[sinceMs], [untilMs]].
  ///
  /// Used by [ImportMode.dateRange]. Without [max] all games in the window are
  /// returned; the use case passes a cap to detect oversized windows.
  factory LichessGamesQuery.inRange({
    required int sinceMs,
    required int untilMs,
    int? max,
  }) => LichessGamesQuery(sinceMs: sinceMs, untilMs: untilMs, max: max);

  // -------------------------------------------------------------------------
  // Object overrides
  // -------------------------------------------------------------------------

  @override
  String toString() =>
      'LichessGamesQuery(sinceMs: $sinceMs, untilMs: $untilMs, '
      'max: $max, ascending: $ascending)';
}

// ---------------------------------------------------------------------------
// LichessApiRepository — abstract interface
// ---------------------------------------------------------------------------

/// Contract that the data layer must fulfil to allow the domain layer to
/// interact with Lichess.
///
/// Implementations must:
/// - Map each [LichessGamesQuery] field to the corresponding API query parameter.
/// - Stream / parse the NDJSON response into typed domain entities.
/// - Translate HTTP 429 into `RateLimitException` and other errors into
///   `ApiException` so callers never deal with raw HTTP concepts.
abstract class LichessApiRepository {
  // -------------------------------------------------------------------------
  // Games
  // -------------------------------------------------------------------------

  /// Fetches a list of games for [username] from the Lichess API, applying the
  /// filters described by [query].
  ///
  /// Returns a list of `(Game, List<GameMove>)` record tuples. Each tuple
  /// contains:
  /// - the parsed [Game] entity with all metadata fields populated, and
  /// - the ordered list of [GameMove] objects that make up the game, **without**
  ///   the `fenBefore` field set (that enrichment is performed by the use case).
  ///
  /// The list is ordered according to [LichessGamesQuery.ascending]:
  /// - `ascending: false` → newest game first.
  /// - `ascending: true`  → oldest game first.
  ///
  /// Throws:
  /// - `RateLimitException` on HTTP 429.
  /// - `ApiException` on any other non-2xx HTTP status.
  /// - `NetworkException` on connectivity failures.
  Future<List<(Game, List<GameMove>)>> getUserGames(
    String username,
    LichessGamesQuery query,
  );

  // -------------------------------------------------------------------------
  // Opening explorer
  // -------------------------------------------------------------------------

  /// Retrieves opening explorer statistics for a given [fen] position.
  ///
  /// Calls the Lichess opening explorer API (`explorer.lichess.ovh/lichess`)
  /// and returns one [OpeningMoveStat] per candidate move available from that
  /// position, enriched with win/draw/loss counts and optional opening names.
  ///
  /// [speed]   Optional time-control filter (e.g. `'blitz'`, `'rapid'`).
  /// [ratings] Optional list of rating buckets (e.g. `['1600', '1800']`).
  /// [since]   Optional lower bound as `'YYYY-MM'` string.
  ///
  /// Throws `RateLimitException` or `ApiException` on failure.
  Future<List<OpeningMoveStat>> getMovesForPosition({
    required String fen,
    String? speed,
    List<String>? ratings,
    String? since,
  });

  /// Alias for [getMovesForPosition], kept for backwards compatibility with
  /// call sites that were written before the method was renamed.
  Future<List<OpeningMoveStat>> getOpeningStats({
    required String fen,
    String? speed,
    List<String>? ratings,
    String? since,
  });
}
