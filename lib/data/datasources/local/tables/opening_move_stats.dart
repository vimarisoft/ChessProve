import 'package:drift/drift.dart';

@TableIndex.sql(
  'CREATE INDEX IF NOT EXISTS idx_oms_lookup '
  'ON opening_move_stats(fen, filter_speed, filter_variant, filter_ratings, filter_since, move_san, move_uci)',
)
@DataClassName('OpeningMoveStatDTO')
class OpeningMoveStats extends Table {
  // ── Composite key ────────────────────────────────────────────────────────
  // PRIMARY KEY declared below with primaryKey override
  TextColumn get fen => text()();
  TextColumn get moveUci => text()();
  TextColumn get filterVariant => text().withDefault(const Constant(''))();
  TextColumn get filterSpeed => text().withDefault(const Constant(''))();
  TextColumn get filterRatings => text().withDefault(const Constant(''))();
  TextColumn get filterSince => text().withDefault(const Constant(''))();
  // ── Global stats of the position ──────────────────────────────────────────  IntColumn get globalWhite => integer()();
  IntColumn get globalWhite => integer()();
  IntColumn get globalDraws => integer()();
  IntColumn get globalBlack => integer()();

  /// ECO of the position's global opening (e.g. "B20"). Nullable if the API does not return it. TextColumn get globalEco => text().nullable()();
  TextColumn get globalEco => text().nullable()();

  /// Name of the global opening (e.g. "Sicilian Defense"). Nullable. TextColumn get globalName => text().nullable()();
  TextColumn get globalName => text().nullable()();

  // ── Stats of the specific move ────────────────────────────────────────────
  TextColumn get moveSan => text()();
  IntColumn get averageRating => integer()();
  IntColumn get white => integer()();
  IntColumn get draws => integer()();
  IntColumn get black => integer()();

  /// ECO of the opening resulting after this move. Nullable.
  TextColumn get eco => text().nullable()();

  /// Name of the opening resulting after this move. Nullable.
  TextColumn get name => text().nullable()();

  // ── Metadata ──────────────────────────────────────────────────────────────
  /// UTC timestamp of when the API was queried (ISO-8601).
  TextColumn get dateRetrieved => text()();

  // ── Indexes ────────────────────────────────────────────────────────────────
  @override
  Set<Column> get primaryKey => {
    fen,
    moveUci,
    filterVariant,
    filterSpeed,
    filterRatings,
    filterSince,
  };
}
