import 'package:drift/drift.dart';
import 'package:chess_prove/domain/entities/division.dart';
import 'package:chess_prove/domain/entities/game_annotation.dart';
import '../../domain/entities/game.dart';
import '../../domain/entities/players.dart';
import '../../domain/entities/player.dart';
import '../../domain/entities/user.dart';
import '../../domain/entities/player_analysis.dart';
import '../../domain/entities/opening.dart';
import '../../domain/entities/clock.dart';
// domain entity

// Imports the database for the generated classes (Companion, Table classes)
import '../datasources/local/database/database.dart';

// DTO → Entity (almost no conversion needed)
extension GameDTOToDomainMapper on GameDTO {
  Game toDomain() {
    return Game(
      id: id,
      rated: rated,
      variant: variant,
      speed: speed,
      perf: perf,
      createdAt: createdAt,
      lastMoveAt: lastMoveAt,
      status: status,
      players: Players(
        white: Player(
          user: whiteUserId != null
              ? User(id: whiteUserId!, name: whiteName ?? '')
              : null,
          name: whiteName,
          rating: whiteRating,
          ratingDiff: whiteRatingDiff,
          analysis: PlayerAnalysis(
            inaccuracy: whiteInaccuracy,
            mistake: whiteMistake,
            blunder: whiteBlunder,
            acpl: whiteAcpl,
            accuracy: whiteAccuracy,
          ),
        ),
        black: Player(
          user: blackUserId != null
              ? User(id: blackUserId!, name: blackName ?? '')
              : null,
          name: blackName,
          rating: blackRating,
          ratingDiff: blackRatingDiff,
          analysis: PlayerAnalysis(
            inaccuracy: blackInaccuracy,
            mistake: blackMistake,
            blunder: blackBlunder,
            acpl: blackAcpl,
            accuracy: blackAccuracy,
          ),
        ),
      ),
      winner: winner,
      moves: moves,
      initialFen: initialFen,
      pgn: pgn,
      lastFen: lastFen,
      /*
    clocks:clocks, // NEW: List of clock times (integer array)
     division:division, // NEW: Object with game phases (e.g. {"middle":12})
    analysis:analysis, // NEW: Move-by-move analysis (array of objects)
  */
      opening: openingEco != null && openingName != null
          ? Opening(eco: openingEco!, name: openingName!, ply: openingPly ?? 0)
          : null,
      clock: clockInitial != null && clockIncrement != null
          ? Clock(initial: clockInitial!, increment: clockIncrement!)
          : null,
      division: (middlePly != null || endPly != null)
          ? Division(middlePly: middlePly, endPly: endPly)
          : null,
      daysPerTurn: null,
      annotation: null,
    );
  }
}

// Extension for the domain entity
extension GameToCompanionMapper on Game {
  GamesCompanion toCompanion() {
    return GamesCompanion(
      id: Value(id),
      rated: Value(rated),
      variant: Value(variant),
      speed: Value(speed),
      perf: Value(perf),
      createdAt: Value(createdAt),
      lastMoveAt: Value(lastMoveAt),
      status: Value(status),
      winner: Value(winner),
      moves: Value(moves),
      initialFen: Value(initialFen),
      pgn: Value(pgn),
      lastFen: Value(lastFen),
      /*
    clocks:Value(clocks), // NEW: List of clock times (integer array)
     division:Value(division), // NEW: Object with game phases (e.g. {"middle":12})
    analysis:Value(analysis), // NEW: Move-by-move analysis (array of objects)
*/
      // White
      whiteName: Value(players.white.user?.name ?? players.white.name),
      whiteRating: Value(players.white.rating),
      whiteUserId: Value(players.white.user?.id),
      whiteRatingDiff: Value(players.white.ratingDiff),
      whiteInaccuracy: Value(players.white.analysis?.inaccuracy),
      whiteMistake: Value(players.white.analysis?.mistake),
      whiteBlunder: Value(players.white.analysis?.blunder),
      whiteAcpl: Value(players.white.analysis?.acpl),
      whiteAccuracy: Value(players.white.analysis?.accuracy),

      // Black
      blackName: Value(players.black.user?.name ?? players.black.name),
      blackRating: Value(players.black.rating),
      blackUserId: Value(players.black.user?.id),
      blackRatingDiff: Value(players.black.ratingDiff),
      blackInaccuracy: Value(players.black.analysis?.inaccuracy),
      blackMistake: Value(players.black.analysis?.mistake),
      blackBlunder: Value(players.black.analysis?.blunder),
      blackAcpl: Value(players.black.analysis?.acpl),
      blackAccuracy: Value(players.black.analysis?.accuracy),

      // Opening
      openingEco: Value(opening?.eco),
      openingName: Value(opening?.name),
      openingPly: Value(opening?.ply),

      // Clock
      clockInitial: Value(clock?.initial),
      clockIncrement: Value(clock?.increment),

      // Phases
      middlePly: Value(division?.middlePly),
      endPly: Value(division?.endPly),
    );
  }
}

extension AnnotationDTOToDomainGameMapper on GameAnnotationDTO {
  Game toDomainGame(Game game) {
    return game.copyWith(
      annotation: GameAnnotation(
        gameId: gameId,
        reviewed: reviewed,
        openingStatsRetrieved: openingStatsRetrieved,
        favorite: favorite,
        reviewDate: reviewDate,
        notes: notes,
        userId: userId,
        userIsWhite: userIsWhite,
        userNameAtTime: userNameAtTime,
      ),
    );
  }
}

extension AnnotationDTOToDomainMapper on GameAnnotationDTO {
  GameAnnotation toDomain() {
    return GameAnnotation(
      gameId: gameId,
      reviewed: reviewed,
      openingStatsRetrieved: openingStatsRetrieved,
      favorite: favorite,
      reviewDate: reviewDate,
      notes: notes,
      userId: userId,
      userIsWhite: userIsWhite,
      userNameAtTime: userNameAtTime,
    );
  }
}

// Extension for the domain entity
extension GameAnnotationToCompanionMapper on GameAnnotation {
  GameAnnotationsCompanion toCompanion() {
    return GameAnnotationsCompanion(
      gameId: Value(gameId),
      reviewed: Value(reviewed),
      openingStatsRetrieved: Value(openingStatsRetrieved),
      favorite: Value(favorite),
      reviewDate: Value(reviewDate),
      notes: Value(notes),
      userId: Value(userId),
      userIsWhite: Value(userIsWhite),
      userNameAtTime: Value(userNameAtTime),
    );
  }
}
