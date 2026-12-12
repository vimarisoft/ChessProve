import 'package:drift/drift.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';

import '../datasources/local/database/database.dart';

// ─────────────────────────────────────────────────────────────────────────────
// DTO → Domain entity
// ─────────────────────────────────────────────────────────────────────────────

extension OpeningMoveStatDTOToDomainMapper on OpeningMoveStatDTO {
  OpeningMoveStat toDomain() {
    return OpeningMoveStat(
      fen: fen,
      globalWhite: globalWhite,
      globalDraws: globalDraws,
      globalBlack: globalBlack,
      globalEco: globalEco,
      globalName: globalName,
      moveUci: moveUci,
      moveSan: moveSan,
      averageRating: averageRating,
      white: white,
      draws: draws,
      black: black,
      eco: eco,
      name: name,
      dateRetrieved: DateTime.parse(dateRetrieved).toUtc(),
      filterVariant: filterVariant,
      filterSpeed: filterSpeed,
      filterRatings: filterRatings,
      filterSince: filterSince,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Domain entity → Companion (for inserting / updating)
// ─────────────────────────────────────────────────────────────────────────────
extension OpeningMoveStatToCompanionMapper on OpeningMoveStat {
  OpeningMoveStatsCompanion toCompanion() {
    return OpeningMoveStatsCompanion(
      fen: Value(fen),
      globalWhite: Value(globalWhite),
      globalDraws: Value(globalDraws),
      globalBlack: Value(globalBlack),
      globalEco: Value(globalEco),
      globalName: Value(globalName),
      moveUci: Value(moveUci),
      moveSan: Value(moveSan),
      averageRating: Value(averageRating),
      white: Value(white),
      draws: Value(draws),
      black: Value(black),
      eco: Value(eco),
      name: Value(name),
      dateRetrieved: Value(dateRetrieved.toIso8601String()),
      filterVariant: Value(filterVariant),
      filterSpeed: Value(filterSpeed),
      filterRatings: Value(filterRatings),

      filterSince: Value(filterSince),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// List of DTOs → List of entities (convenience helper)
// ─────────────────────────────────────────────────────────────────────────────
extension OpeningMoveStatDTOListMapper on List<OpeningMoveStatDTO> {
  List<OpeningMoveStat> toDomain() => map((dto) => dto.toDomain()).toList();
}
