// ---------------------------------------------------------------------------
// game_move_mappers.dart
//
// Mappers between the Drift-generated DTOs (data layer) and the pure domain
// entities (GameMove / GameMoveAnnotation).
//
// KEY DESIGN DECISION — transient `game` field
// ---------------------------------------------
// GameMove has an optional `Game? game` field that is NEVER persisted.
// It is populated at the repository level when the caller needs to display
// game-level data (e.g. createdAt date) alongside move data.
//
// The mapper supports this via an optional [gameDto] parameter in toDomain().
// toCompanion() deliberately omits the field — Drift only sees persisted cols.
// ---------------------------------------------------------------------------

import 'package:drift/drift.dart';
import 'package:chess_prove/data/mappers/game_mappers.dart';
import 'package:chess_prove/domain/entities/division.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/game_move_annotation.dart';

// Imports the database for the generated classes (Companion, Table classes)
import '../datasources/local/database/database.dart';

// ---------------------------------------------------------------------------
// GameMoveDTO → GameMove (domain entity)
// ---------------------------------------------------------------------------
extension GameMoveDTOToDomainMapper on GameMoveDTO {
  /// Converts a [GameMoveDTO] (Drift row) to the domain [GameMove].
  ///
  /// [gameDto] is OPTIONAL and TRANSIENT:
  ///   - Pass it when you need game-level data on the move (e.g. blunder lists).
  ///   - Omit it (or pass null) for single-game move lists where [Game] is
  ///     already available in the caller's scope.
  ///   - It is NEVER written back to the database — see [toCompanion].
  GameMove toDomain({GameDTO? gameDto}) {
    return GameMove(
      gameId: gameId,
      moveNumber: moveNumber,
      halfMove: halfMove,
      san: san,
      uci: uci,
      fenBefore: fenBefore,
      evalBefore: evalBefore,
      evalBefore2: evalBefore2,
      evalBefore3: evalBefore3,
      evalAfter: evalAfter,
      mateBefore: mateBefore,
      mateAfter: mateAfter,
      clockCentis: clockCentis,
      clockCentisOpponent: clockCentisOpponent,
      phase: phase == null ? null : GamePhase.values[phase!],
      best: best,
      variation: variation,
      judgmentName: judgmentName,
      judgmentComment: judgmentComment,
      materialBefore3: materialBefore3,
      materialBefore2: materialBefore2,
      materialBefore: materialBefore,
      materialAfter: materialAfter,
      materialAfter2: materialAfter2,
      materialAfter3: materialAfter3,
      materialAfter4: materialAfter4,
      materialAfter5: materialAfter5,
      materialAfter6: materialAfter6,
      materialAfter7: materialAfter7,

      // Transient enrichment: convert GameDTO → Game domain entity if provided.
      // GameDTOToDomainMapper.toDomain() lives in game_mappers.dart.
      game: gameDto?.toDomain(),
    );
  }
}

// ---------------------------------------------------------------------------
// GameMoveAnnotationDTO → GameMoveAnnotation (domain entity)
// ---------------------------------------------------------------------------
extension GameMoveAnnotationDTOToDomainMapper on GameMoveAnnotationDTO {
  /// Converts a [GameMoveAnnotationDTO] to the domain [GameMoveAnnotation].
  GameMoveAnnotation toDomain() {
    return GameMoveAnnotation(
      gameId: gameId,
      moveNumber: moveNumber,
      halfMove: halfMove,

      reviewed: reviewed,

      timesSeen: timesSeen,
      timesCorrect: timesCorrect,
      failRatio: failRatio,
    );
  }
}

// ---------------------------------------------------------------------------
// GameMoveAnnotationDTO → GameMove  (convenience enrichment)
// ---------------------------------------------------------------------------
extension GameMoveAnnotationDTOToDomainGameMapper on GameMoveAnnotationDTO {
  /// Returns a copy of [gameMove] with [gameMoveAnnotation] populated from
  /// this DTO. Useful when joining move + annotation rows in a single pass.
  GameMove toDomainGameMove(GameMove gameMove) {
    final annotation = GameMoveAnnotation(
      gameId: gameId,
      moveNumber: moveNumber,
      halfMove: halfMove,

      reviewed: reviewed,

      timesSeen: timesSeen,
      timesCorrect: timesCorrect,
      failRatio: failRatio,
    );
    return gameMove.copyWith(gameMoveAnnotation: annotation);
  }
}

// ---------------------------------------------------------------------------
// GameMove → GameMovesCompanion  (domain entity → Drift companion for writes)
// ---------------------------------------------------------------------------
extension GameMoveToCompanionMapper on GameMove {
  /// Converts the domain [GameMove] to a [GameMovesCompanion] for persistence.
  ///
  /// NOTE: The transient [game] field is intentionally OMITTED here.
  /// Drift only persists columns that belong to the GameMoves table.
  GameMovesCompanion toCompanion() {
    return GameMovesCompanion(
      gameId: Value(gameId),
      moveNumber: Value(moveNumber),
      halfMove: Value(halfMove),
      san: Value(san),
      // Nullable fields use Value.absent() when null to avoid overwriting
      // existing DB values with null on partial updates.
      uci: uci == null ? const Value.absent() : Value(uci),
      fenBefore: fenBefore == null ? const Value.absent() : Value(fenBefore),
      evalBefore: evalBefore == null ? const Value.absent() : Value(evalBefore),
      evalBefore2: evalBefore2 == null
          ? const Value.absent()
          : Value(evalBefore2),
      evalBefore3: evalBefore3 == null
          ? const Value.absent()
          : Value(evalBefore3),
      evalAfter: evalAfter == null ? const Value.absent() : Value(evalAfter),
      mateBefore: mateBefore == null ? const Value.absent() : Value(mateBefore),
      mateAfter: mateAfter == null ? const Value.absent() : Value(mateAfter),
      clockCentis: clockCentis == null
          ? const Value.absent()
          : Value(clockCentis),
      clockCentisOpponent: clockCentisOpponent == null
          ? const Value.absent()
          : Value(clockCentisOpponent),
      phase: phase == null ? const Value.absent() : Value(phase!.index),
      best: best == null ? const Value.absent() : Value(best),
      variation: variation == null ? const Value.absent() : Value(variation),
      judgmentName: judgmentName == null
          ? const Value.absent()
          : Value(judgmentName),
      judgmentComment: judgmentComment == null
          ? const Value.absent()
          : Value(judgmentComment),

      materialBefore3: materialBefore3 == null
          ? const Value.absent()
          : Value(materialBefore3),
      materialBefore2: materialBefore2 == null
          ? const Value.absent()
          : Value(materialBefore2),
      materialBefore: materialBefore == null
          ? const Value.absent()
          : Value(materialBefore),
      materialAfter: materialAfter == null
          ? const Value.absent()
          : Value(materialAfter),

      materialAfter2: materialAfter2 == null
          ? const Value.absent()
          : Value(materialAfter2),
      materialAfter3: materialAfter3 == null
          ? const Value.absent()
          : Value(materialAfter3),
      materialAfter4: materialAfter4 == null
          ? const Value.absent()
          : Value(materialAfter4),
      materialAfter5: materialAfter5 == null
          ? const Value.absent()
          : Value(materialAfter5),
      materialAfter6: materialAfter6 == null
          ? const Value.absent()
          : Value(materialAfter6),
      materialAfter7: materialAfter7 == null
          ? const Value.absent()
          : Value(materialAfter7),

      // `game` → NOT included. This field is transient and has no DB column.
    );
  }
}

// ---------------------------------------------------------------------------
// GameMove → GameMoveAnnotationsCompanion  (annotations table)
// ---------------------------------------------------------------------------
extension GameMoveToAnnotationCompanionMapper on GameMove {
  /// Converts the annotation portion of a [GameMove] to a Drift companion
  /// for the GameMoveAnnotations table.
  GameMoveAnnotationsCompanion toAnnotationCompanion() {
    return GameMoveAnnotationsCompanion(
      gameId: Value(gameId),
      moveNumber: Value(moveNumber),
      halfMove: Value(halfMove),

      reviewed: Value(gameMoveAnnotation?.reviewed ?? false),

      timesSeen: Value(gameMoveAnnotation?.timesSeen ?? 0),
      timesCorrect: Value(gameMoveAnnotation?.timesCorrect ?? 0),
      failRatio: Value(gameMoveAnnotation?.failRatio ?? 0.0),
    );
  }
}
