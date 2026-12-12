// domain/entities/game_stats.dart
//
// Pure domain entities that carry all pre-computed statistics shown on the
// Stats screen.  These classes contain NO business logic: every value is
// calculated at the DAO/use-case level and stored here as immutable data.
//
// ## Design rationale
//
// Rather than exposing raw lists of [Game] or [GameMove] to the presentation
// layer and computing statistics there, we push all aggregation down to SQL
// (see [GameStatsDao]) and surface only the final numbers.  This keeps the UI
// layer trivially simple and makes the stats easy to unit-test independently.
//
// ## Freezed
//
// All classes use @freezed so they are immutable, implement == by value, and
// come with a [copyWith] for free.  The generated files must be produced by
// running `flutter pub run build_runner build`.

import 'package:freezed_annotation/freezed_annotation.dart';

part 'game_stats.freezed.dart';

// ─────────────────────────────────────────────────────────────────────────────
// WeeklySnapshot
// ─────────────────────────────────────────────────────────────────────────────

/// Statistics for a single calendar week, used to populate the trend chart.
///
/// [weekStart] is always the Monday of the corresponding ISO week (time
/// component set to 00:00:00 UTC) so that snapshots sort and compare cleanly.
///
/// [blundersPerGame] is the ratio of the selected blunder type (chosen by the
/// user in the chart's segmented-button selector) to [totalGames] for that
/// week.  When [totalGames] is 0 the value is 0.0 to avoid division-by-zero.
@freezed
abstract class WeeklySnapshot with _$WeeklySnapshot {
  const factory WeeklySnapshot({
    /// Monday of this ISO week (UTC midnight).
    required DateTime weekStart,

    /// Total games played during this week (across all aliases and colors).
    required int totalGames,

    /// Games the user won during this week.
    required int wins,

    /// Games that ended in a draw during this week.
    required int draws,

    /// Games the user lost during this week.
    required int losses,

    /// Total missed opportunities during this week.
    required int opportunities,
  }) = _WeeklySnapshot;

  const WeeklySnapshot._();
}

// ─────────────────────────────────────────────────────────────────────────────
// AliasStats
// ─────────────────────────────────────────────────────────────────────────────

/// Number of games imported under a single Lichess username (alias).
///
/// [percentage] is the fraction of [gameCount] over the total number of games
/// in the database, expressed as a value in [0, 1].
@freezed
abstract class AliasStats with _$AliasStats {
  const factory AliasStats({
    /// Lichess username as stored in the game's white/black name fields.
    required String username,

    /// Number of games where this username appears as either player.
    required int gameCount,

    /// Fraction of this alias's games over the total game count [0..1].
    required double percentage,
  }) = _AliasStats;
}

// ─────────────────────────────────────────────────────────────────────────────
// ColorStats
// ─────────────────────────────────────────────────────────────────────────────

/// Win/draw/loss counts and blunder rates split by the color the user played.
@freezed
abstract class ColorStats with _$ColorStats {
  const factory ColorStats({
    /// Games where the user played White.
    required int gamesAsWhite,

    /// Games where the user played Black.
    required int gamesAsBlack,

    /// Wins as White.
    required int winsAsWhite,

    /// Draws as White.
    required int drawsAsWhite,

    /// Losses as White.
    required int lossesAsWhite,

    /// Wins as Black.
    required int winsAsBlack,

    /// Draws as Black.
    required int drawsAsBlack,

    /// Losses as Black.
    required int lossesAsBlack,
  }) = _ColorStats;

  const ColorStats._();

  /// Win rate as White [0..1].  Returns 0 when no games as White.
  double get winRateWhite =>
      gamesAsWhite == 0 ? 0.0 : winsAsWhite / gamesAsWhite;

  /// Win rate as Black [0..1].  Returns 0 when no games as Black.
  double get winRateBlack =>
      gamesAsBlack == 0 ? 0.0 : winsAsBlack / gamesAsBlack;
}

// ─────────────────────────────────────────────────────────────────────────────
// GameStats  (root aggregate)
// ─────────────────────────────────────────────────────────────────────────────

/// Root statistics object surfaced to the presentation layer.
///
/// Assembled by [GetGameStatsUseCase] from data returned by [GameStatsDao].
/// All fields are pre-computed; the UI never performs arithmetic on raw lists.
///
/// ## Nullability
///
/// [GameStats] is non-nullable everywhere.  When the database is empty the use
/// case returns a [GameStats.empty()] sentinel so the UI can display a
/// zero-state without null-checking every field.
@freezed
abstract class GameStats with _$GameStats {
  const factory GameStats({
    // ── Global summary ────────────────────────────────────────────────────

    /// Total number of games stored in the local database.
    required int totalGames,

    /// Games the user has marked as reviewed.
    required int reviewedGames,

    /// Games the user has marked as favorite.
    required int favoriteGames,

    /// Total wins across all aliases and colors.
    required int totalWins,

    /// Total draws across all aliases and colors.
    required int totalDraws,

    /// Total losses across all aliases and colors.
    required int totalLosses,

    // ── Alias breakdown ───────────────────────────────────────────────────

    /// Per-alias game counts, sorted descending by [AliasStats.gameCount].
    required List<AliasStats> aliasStats,

    // ── By-color breakdown ───────────────────────────────────────────────

    /// Win/draw/loss and error rates split by the color the user played.
    required ColorStats colorStats,

    // ── Trend data ────────────────────────────────────────────────────────

    /// Weekly snapshots ordered chronologically (oldest first).
    ///
    /// The list spans the full date range of the imported games; the chart
    /// widget applies a sliding window to show the selected number of weeks.
    required List<WeeklySnapshot> weeklySnapshots,
  }) = _GameStats;

  const GameStats._();

  // ── Convenience getters ───────────────────────────────────────────────────

  /// Win rate across all games [0..1].
  double get winRate => totalGames == 0 ? 0.0 : totalWins / totalGames;

  /// Draw rate across all games [0..1].
  double get drawRate => totalGames == 0 ? 0.0 : totalDraws / totalGames;

  /// Loss rate across all games [0..1].
  double get lossRate => totalGames == 0 ? 0.0 : totalLosses / totalGames;

  /// Games reviewed rate [0..1].
  double get reviewedGameRate =>
      totalGames == 0 ? 0.0 : reviewedGames / totalGames;

  // ── Empty sentinel ────────────────────────────────────────────────────────

  /// Returns a zero-value [GameStats] used when the database is empty.
  ///
  /// The UI checks [totalGames] == 0 to decide whether to show a zero-state
  /// instead of a stats panel full of zeros.
  factory GameStats.empty() => GameStats(
    totalGames: 0,
    reviewedGames: 0,
    favoriteGames: 0,
    totalWins: 0,
    totalDraws: 0,
    totalLosses: 0,
    aliasStats: const [],

    colorStats: const ColorStats(
      gamesAsWhite: 0,
      gamesAsBlack: 0,
      winsAsWhite: 0,
      drawsAsWhite: 0,
      lossesAsWhite: 0,
      winsAsBlack: 0,
      drawsAsBlack: 0,
      lossesAsBlack: 0,
    ),
    weeklySnapshots: const [],
  );
}
