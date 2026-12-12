import 'package:drift/drift.dart';
import 'package:chess_prove/domain/entities/opening_position_annotation.dart';

import '../datasources/local/database/database.dart';

// ─────────────────────────────────────────────────────────────────────────────
// DTO → Domain entity
// ─────────────────────────────────────────────────────────────────────────────

extension OpeningPositionAnnotationDTOToDomainMapper
    on OpeningPositionAnnotationDTO {
  OpeningPositionAnnotation toDomain() => OpeningPositionAnnotation(
    fen: fen,
    timesSeen: timesSeen,
    timesCorrect: timesCorrect,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Domain entity → Companion (insert / upsert)
// ─────────────────────────────────────────────────────────────────────────────

extension OpeningPositionAnnotationToCompanionMapper
    on OpeningPositionAnnotation {
  OpeningPositionAnnotationsCompanion toCompanion() =>
      OpeningPositionAnnotationsCompanion(
        fen: Value(fen),
        timesSeen: Value(timesSeen),
        timesCorrect: Value(timesCorrect),
      );
}
