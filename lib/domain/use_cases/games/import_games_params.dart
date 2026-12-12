// ignore_for_file: public_member_api_docs

/// Defines parameters and mode strategy for the [ImportGamesFromLichessUseCase].
///
/// This file is intentionally kept separate from the use case itself to follow
/// the Single Responsibility Principle: the params are pure data-transfer
/// objects that any caller can construct without depending on any use-case
/// logic.
///
/// Usage example:
/// ```dart
/// final params = ImportGamesParams(
///   username: 'userid',
///   mode: ImportMode.newer,
///   count: 20,
/// );
/// ```
library;

/// Maximum number of games a single import may request or return.
const int kMaxImportGames = 500;

/// Thrown when an import would exceed [kMaxImportGames].
class ImportLimitExceededException implements Exception {
  const ImportLimitExceededException();

  @override
  String toString() =>
      'Cannot import more than $kMaxImportGames games at once. '
      'Reduce the number of games or the date range.';
}

// ---------------------------------------------------------------------------
// ImportMode
// ---------------------------------------------------------------------------

/// Defines the strategy used to decide **which** Lichess games to import.
///
/// Each value maps directly to a specific combination of Lichess API query
/// parameters (`since`, `until`, `max`, `sort`) so that only the requested
/// slice of data is downloaded, avoiding full-history fetches.
///
/// - [newer]    → games played **after** the newest already-stored game.
/// - [older]    → games played **before** the oldest already-stored game.
/// - [dateRange] → games played **within** an explicit date window.
enum ImportMode {
  /// Imports the [ImportGamesParams.count] games played immediately **after**
  /// the newest game already stored locally.
  ///
  /// **With existing data:** The API is called with `since = newestStoredMs`,
  /// `sort = dateAsc`, and `max = count`.  Using ascending order is essential:
  /// it makes Lichess return the games *closest* to the anchor rather than
  /// the most-recent ones overall, so that at most [ImportGamesParams.count]
  /// games are fetched per call and no temporal gap can form between the
  /// stored data and the new batch even when many more new games exist.
  ///
  /// **Without existing data:** The API is called with `max = count` and
  /// `sort = dateDesc`, returning the [ImportGamesParams.count] most recent
  /// games on the account.
  newer,

  /// Imports games played **before** the oldest game already in the local
  /// database, allowing the user to browse backwards through history.
  ///
  /// **With existing data:** The API is called with
  /// `until = oldestStoredMs - 1`, `sort=dateDesc`, and `max = count`.
  /// Anchoring to `oldestStoredMs - 1` ensures continuity: the imported batch
  /// ends exactly where the existing data begins.
  ///
  /// **Without existing data:** The API is called with `sort=dateAsc` and
  /// `max = count`, returning the [ImportGamesParams.count] oldest games on
  /// the account.
  older,

  /// Imports all games played within the half-open interval
  /// `[startDate, endDate]`.
  ///
  /// The API is called with `since = startDate` and `until = endDate`.
  /// [ImportGamesParams.startDate] and [ImportGamesParams.endDate] are both
  /// required when this mode is selected; an [ArgumentError] is thrown
  /// otherwise. A window holding more than [kMaxImportGames] games throws
  /// [ImportLimitExceededException].
  dateRange,
}

// ---------------------------------------------------------------------------
// ImportGamesParams
// ---------------------------------------------------------------------------

/// Immutable value object that carries all input data needed by
/// [ImportGamesFromLichessUseCase.call].
///
/// Instances are created by callers (e.g. a Riverpod notifier or a widget)
/// and passed directly to the use case.  The use case never modifies them.
class ImportGamesParams {
  // -------------------------------------------------------------------------
  // Fields
  // -------------------------------------------------------------------------

  /// The Lichess username whose games should be imported.
  ///
  /// Must match the exact casing used by Lichess (the API is case-insensitive,
  /// but the local database key is stored in the original casing returned by
  /// the API).
  final String username;

  /// Which temporal strategy to apply when selecting games. Defaults to
  /// [ImportMode.newer].
  final ImportMode mode;

  /// Maximum number of games to import in a single call.
  ///
  /// Used only by [ImportMode.newer] (when no local data exists) and
  /// [ImportMode.older].  Ignored for [ImportMode.dateRange].
  ///
  /// Defaults to `20`. Must not exceed [kMaxImportGames].
  final int count;

  /// Inclusive lower bound for [ImportMode.dateRange].
  ///
  /// Ignored when [mode] is not [ImportMode.dateRange].
  final DateTime? startDate;

  /// Inclusive upper bound for [ImportMode.dateRange].
  ///
  /// Ignored when [mode] is not [ImportMode.dateRange].
  final DateTime? endDate;

  // -------------------------------------------------------------------------
  // Constructor
  // -------------------------------------------------------------------------

  /// Creates an [ImportGamesParams] instance.
  ///
  /// [username] and [mode] are required.  [startDate] and [endDate] must both
  /// be provided when [mode] is [ImportMode.dateRange]; the use case will
  /// throw an [ArgumentError] at runtime if they are missing.
  const ImportGamesParams({
    required this.username,
    this.mode = ImportMode.newer,
    this.count = 20,
    this.startDate,
    this.endDate,
  });

  // -------------------------------------------------------------------------
  // Validation helper
  // -------------------------------------------------------------------------

  /// Validates that the params are internally consistent.
  ///
  /// Throws [ArgumentError] when [mode] is [ImportMode.dateRange] but either
  /// [startDate] or [endDate] is null, or when [startDate] is after [endDate].
  /// Throws [ImportLimitExceededException] when [count] exceeds
  /// [kMaxImportGames] in the modes that use it.
  ///
  /// The use case calls this at the start of [ImportGamesFromLichessUseCase.call]
  /// so callers do not need to validate manually.
  void validate() {
    if (mode != ImportMode.dateRange && count > kMaxImportGames) {
      throw const ImportLimitExceededException();
    }
    if (mode == ImportMode.dateRange) {
      if (startDate == null || endDate == null) {
        throw ArgumentError(
          'Both startDate and endDate are required when mode is dateRange.',
        );
      }
      if (startDate!.isAfter(endDate!)) {
        throw ArgumentError(
          'startDate ($startDate) must not be after endDate ($endDate).',
        );
      }
    }
  }

  // -------------------------------------------------------------------------
  // Object overrides
  // -------------------------------------------------------------------------

  @override
  String toString() =>
      'ImportGamesParams(username: $username, mode: $mode, count: $count, '
      'startDate: $startDate, endDate: $endDate)';
}
