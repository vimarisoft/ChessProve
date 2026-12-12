// data/datasources/local/daos/fen_opening_info_dao.dart

import 'package:drift/drift.dart';
import 'package:chess_prove/data/datasources/local/tables/fen_opening_infos.dart';
import '../database/database.dart';

part 'fen_opening_info_dao.g.dart';

/// DAO for the [FenOpeningInfos] table.
///
/// Responsibilities:
///   - Upsert a single [FenOpeningInfoDTO] (called during game import).
///   - Batch upsert a list of DTOs (called at end of import sequence).
///   - Query by FEN (called by the repository layer).
///   - Query by ECO group / super-group (used for filtering the improvement
///     screen).
///
/// All writes use `insertOnConflictUpdate` so re-importing the same game
/// simply refreshes the classification rather than causing a constraint error.
@DriftAccessor(tables: [FenOpeningInfos])
class FenOpeningInfoDao extends DatabaseAccessor<AppDatabase>
    with _$FenOpeningInfoDaoMixin {
  FenOpeningInfoDao(super.db);

  // ── Writes ─────────────────────────────────────────────────────────────────

  /// Upserts a single [FenOpeningInfoDTO].
  ///
  /// Called once per FEN during [ImportOpeningMoveStatsUseCase].
  Future<void> upsertInfo(FenOpeningInfosCompanion info) {
    return into(fenOpeningInfos).insertOnConflictUpdate(info);
  }

  /// Upserts a list of [FenOpeningInfoDTO]s in a single batch transaction.
  ///
  /// Preferred over [upsertInfo] when processing multiple FENs at once,
  /// as a single transaction is significantly faster than N individual writes.
  Future<void> upsertInfos(List<FenOpeningInfosCompanion> infos) async {
    await db.batch((batch) {
      batch.insertAllOnConflictUpdate(fenOpeningInfos, infos);
    });
  }

  // ── Reads ──────────────────────────────────────────────────────────────────

  /// Returns the [FenOpeningInfoDTO] for [fen], or null if not yet computed.
  Future<FenOpeningInfoDTO?> getByFen(String fen) {
    return (select(
      fenOpeningInfos,
    )..where((t) => t.fen.equals(fen))).getSingleOrNull();
  }

  /// Returns all rows matching [ecoGroup], e.g. "B20" for all Sicilians.
  ///
  /// Used to filter the improvement screen by opening family.
  Future<List<FenOpeningInfoDTO>> getByEcoGroup(String ecoGroup) {
    return (select(
      fenOpeningInfos,
    )..where((t) => t.ecoGroup.equals(ecoGroup))).get();
  }

  /// Returns all rows matching [ecoSuperGroup], e.g. "semi_open".
  ///
  /// Used to filter the improvement screen by broad opening category.
  Future<List<FenOpeningInfoDTO>> getByEcoSuperGroup(String ecoSuperGroup) {
    return (select(
      fenOpeningInfos,
    )..where((t) => t.ecoSuperGroup.equals(ecoSuperGroup))).get();
  }

  /// Returns all rows whose [FenOpeningInfoDTO.displayEco] starts with
  /// the given ECO volume letter (A, B, C, D or E).
  ///
  /// Useful for broad "volume-level" filtering when super-groups are not
  /// granular enough.
  Future<List<FenOpeningInfoDTO>> getByEcoLetter(String letter) {
    return (select(
      fenOpeningInfos,
    )..where((t) => t.displayEco.like('${letter.toUpperCase()}%'))).get();
  }
}
