// data/datasources/local/tables/fen_opening_infos.dart

import 'package:drift/drift.dart';

/// Drift table that stores the computed opening classification for each
/// distinct chess position (FEN).
///
/// ## Normalization rationale
///
/// The equivalent data could have been stored as extra columns on
/// [OpeningMoveStats], but that would mean:
///   - Repeating the same ECO fields on every row that shares the same FEN
///     (typically 5-20 candidate moves per position).
///   - Coupling filter-specific stat rows to position-level classification
///     data that is filter-independent.
///
/// A separate table with PK = FEN avoids both issues.
///
/// ## Relationship
///
/// `fen_opening_infos.fen` ← `opening_move_stats.fen`  (1-to-many, optional)
///
/// The JOIN is optional (LEFT JOIN) because:
///   - Stats may be loaded before info is computed.
///   - Very unusual positions may never receive an ECO classification.
///
/// ## Schema version
///
/// Introduced in schema version 3.  See [AppDatabase.migration].
@DataClassName('FenOpeningInfoDTO')
class FenOpeningInfos extends Table {
  // ── Primary key ────────────────────────────────────────────────────────────

  /// The chess position in FEN notation.  Primary key.
  TextColumn get fen => text()();

  // ── Display ECO (fallback-propagated) ─────────────────────────────────────

  /// Best available ECO code for this position.
  ///
  /// Set to [OpeningMoveStat.globalEco] when non-null; otherwise propagated
  /// from the last known ECO in the game move sequence (see
  /// [ImportOpeningMoveStatsUseCase]).  Null only when no ECO has ever
  /// been seen for the entire sequence.
  TextColumn get displayEco => text().nullable()();

  /// Human-readable name corresponding to [displayEco].
  TextColumn get displayName => text().nullable()();

  // ── Semantic group ─────────────────────────────────────────────────────────

  /// First ECO code of the semantically coherent opening family.
  /// e.g. "B20" for the entire Sicilian Defense family (B20-B99).
  /// Computed by [ecoGroup()] in `eco_utils.dart`.
  TextColumn get ecoGroup => text().nullable()();

  /// Human-readable name of the opening family.
  /// e.g. "Sicilian Defence".
  TextColumn get ecoGroupName => text().nullable()();

  // ── Super-group ────────────────────────────────────────────────────────────

  /// Broad pedagogical category key.
  /// One of: 'flank' | 'english' | 'indian_flank' |
  ///         'semi_open' | 'open' | 'closed'
  /// Computed by [ecoSuperGroup()] in `eco_utils.dart`.
  TextColumn get ecoSuperGroup => text().nullable()();

  /// Display name of the super-group.
  /// e.g. "Semi open openings".
  TextColumn get ecoSuperGroupName => text().nullable()();

  // ── Metadata ───────────────────────────────────────────────────────────────

  /// UTC ISO-8601 timestamp of when these fields were last computed.
  /// Used to detect stale entries if the classification logic changes.
  TextColumn get dateCalculated => text()();

  // ── Primary key ────────────────────────────────────────────────────────────

  @override
  Set<Column> get primaryKey => {fen};
}
