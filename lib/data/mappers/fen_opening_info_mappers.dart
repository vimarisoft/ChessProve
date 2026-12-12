// data/mappers/fen_opening_info_mappers.dart

import 'package:drift/drift.dart';
import 'package:chess_prove/domain/entities/fen_opening_info.dart';
import '../datasources/local/database/database.dart';

// ── DTO → Domain ──────────────────────────────────────────────────────────────

extension FenOpeningInfoDTOToDomainMapper on FenOpeningInfoDTO {
  /// Converts a Drift-generated [FenOpeningInfoDTO] to the domain
  /// [FenOpeningInfo] entity.
  ///
  /// [dateCalculated] is stored as an ISO-8601 string in SQLite and parsed
  /// back to [DateTime] here — same convention used by [OpeningMoveStat].
  FenOpeningInfo toDomain() => FenOpeningInfo(
    fen: fen,
    displayEco: displayEco,
    displayName: displayName,
    ecoGroup: ecoGroup,
    ecoGroupName: ecoGroupName,
    ecoSuperGroup: ecoSuperGroup,
    ecoSuperGroupName: ecoSuperGroupName,
    dateCalculated: DateTime.parse(dateCalculated).toUtc(),
  );
}

// ── Domain → Companion ────────────────────────────────────────────────────────

extension FenOpeningInfoToCompanionMapper on FenOpeningInfo {
  /// Converts the domain [FenOpeningInfo] entity to a Drift
  /// [FenOpeningInfosCompanion] suitable for insert / upsert operations.
  ///
  /// Nullable fields use [Value] (not [Value.absent]) so that a re-import
  /// can explicitly clear a previously stored value if the classification
  /// logic changes.
  FenOpeningInfosCompanion toCompanion() => FenOpeningInfosCompanion(
    fen: Value(fen),
    displayEco: Value(displayEco),
    displayName: Value(displayName),
    ecoGroup: Value(ecoGroup),
    ecoGroupName: Value(ecoGroupName),
    ecoSuperGroup: Value(ecoSuperGroup),
    ecoSuperGroupName: Value(ecoSuperGroupName),
    dateCalculated: Value(dateCalculated.toIso8601String()),
  );
}

// ── List helper ───────────────────────────────────────────────────────────────

extension FenOpeningInfoDTOListMapper on List<FenOpeningInfoDTO> {
  /// Convenience: maps a list of DTOs to domain entities in one call.
  List<FenOpeningInfo> toDomain() => map((dto) => dto.toDomain()).toList();
}
