import 'package:drift/drift.dart';

import '../database/database.dart';
import '../tables/opening_move_stats.dart';

part 'opening_move_stats_dao.g.dart';

@DriftAccessor(tables: [OpeningMoveStats])
class OpeningMoveStatsDao extends DatabaseAccessor<AppDatabase>
    with _$OpeningMoveStatsDaoMixin {
  OpeningMoveStatsDao(super.db);
  // ── Writing ───────────────────────────────────────────────────────────────

  /// Inserts or updates a single stat. Overwrites it if the key already exists.
  Future<void> upsertStat(OpeningMoveStatsCompanion stat) {
    return into(openingMoveStats).insertOnConflictUpdate(stat);
  }

  /// Inserts or updates a list of stats in a single transaction (batch).
  Future<void> upsertStats(List<OpeningMoveStatsCompanion> stats) async {
    await db.transaction(() async {
      for (final stat in stats) {
        await into(openingMoveStats).insertOnConflictUpdate(stat);
      }
    });
  }

  /// Deletes all stats for a specific FEN (with optional filters).
  Future<void> deleteByFen(String fen) {
    return (delete(openingMoveStats)..where((t) => t.fen.equals(fen))).go();
  }

  /// Deletes all records from the table.
  Future<void> deleteAll() {
    return delete(openingMoveStats).go();
  }

  // ── Reading ─────────────────────────────────────────────────────────────────

  /// All moves stored for a [fen], without filtering by query filters.
  /// Useful for finding the best alternative move to the user's.
  Future<List<OpeningMoveStatDTO>> getByFen(String fen) {
    return (select(openingMoveStats)..where((t) => t.fen.equals(fen))).get();
  }

  /// The user's specific move: searches by FEN + UCI + exact filters.
  Future<OpeningMoveStatDTO?> getByFenAndMove({
    required String fen,
    required String moveUci,
    String filterVariant = 'standard',
    String? filterSpeed,
    String? filterRatings,
    String? filterSince,
  }) {
    return (select(openingMoveStats)..where(
          (t) =>
              t.fen.equals(fen) &
              t.moveUci.equals(moveUci) &
              t.filterVariant.equals(filterVariant) &
              _nullableEq(t.filterSpeed, filterSpeed) &
              _nullableEq(t.filterRatings, filterRatings) &
              _nullableEq(t.filterSince, filterSince),
        ))
        .getSingleOrNull();
  }

  /// All moves for a FEN under exact filters.
  Future<List<OpeningMoveStatDTO>> getByFenAndFilters({
    required String fen,
    String filterVariant = 'standard',
    String? filterSpeed,
    String? filterRatings,
    String? filterSince,
  }) {
    return (select(openingMoveStats)..where(
          (t) =>
              t.fen.equals(fen) &
              t.filterVariant.equals(filterVariant) &
              _nullableEq(t.filterSpeed, filterSpeed) &
              _nullableEq(t.filterRatings, filterRatings) &
              _nullableEq(t.filterSince, filterSince),
        ))
        .get();
  }

  // ── Stream ──────────────────────────────────────────────────────────────────

  /// Reactive: emits the list every time any stat for [fen] changes.
  Stream<List<OpeningMoveStatDTO>> watchByFen(String fen) {
    return (select(openingMoveStats)..where((t) => t.fen.equals(fen))).watch();
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────

  /// a null value is stored as an empty string
  Expression<bool> _nullableEq(GeneratedColumn<String> col, String? value) {
    return value == null ? col.equals('') : col.equals(value);
  }
}
