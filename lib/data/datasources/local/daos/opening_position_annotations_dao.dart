import 'package:drift/drift.dart';
import 'package:chess_prove/data/datasources/local/database/database.dart';
import 'package:chess_prove/data/datasources/local/tables/opening_position_annotations.dart';
import 'package:chess_prove/data/mappers/opening_position_annotation_mappers.dart';
import 'package:chess_prove/domain/entities/opening_position_annotation.dart';

part 'opening_position_annotations_dao.g.dart';

@DriftAccessor(tables: [OpeningPositionAnnotations])
class OpeningPositionAnnotationsDao extends DatabaseAccessor<AppDatabase>
    with _$OpeningPositionAnnotationsDaoMixin {
  OpeningPositionAnnotationsDao(super.db);

  // ── Queries ────────────────────────────────────────────────────────────────

  Future<OpeningPositionAnnotation?> getByFen(String fen) async {
    final row = await (select(
      openingPositionAnnotations,
    )..where((t) => t.fen.equals(fen))).getSingleOrNull();
    return row?.toDomain();
  }

  // ── Writes ─────────────────────────────────────────────────────────────────

  /// Increments [timesSeen] by 1 and optionally [timesCorrect] by 1.
  ///
  /// Uses a plain INSERT with initial values of 1/0, and ON CONFLICT adds
  /// to the existing row via `excluded` — the standard SQLite upsert pattern.
  Future<void> recordResult({
    required String fen,
    required bool wasCorrect,
  }) async {
    final correctIncrement = wasCorrect ? 1 : 0;
    await customStatement(
      '''
      INSERT INTO opening_position_annotations (fen, times_seen, times_correct)
      VALUES (?, 1, ?)
      ON CONFLICT(fen) DO UPDATE SET
        times_seen    = times_seen + 1,
        times_correct = times_correct + ?
      ''',
      [fen, correctIncrement, correctIncrement],
    );
  }

  /// Full upsert — replaces the row for [annotation.fen] entirely.
  Future<void> upsert(OpeningPositionAnnotation annotation) async {
    await into(
      openingPositionAnnotations,
    ).insertOnConflictUpdate(annotation.toCompanion());
  }
}
