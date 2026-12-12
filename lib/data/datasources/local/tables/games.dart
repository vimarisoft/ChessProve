import 'package:drift/drift.dart';

@DataClassName('GameDTO')
class Games extends Table {
  // Unique game identifier
  TextColumn get id => text()(); // PRIMARY KEY

  // General metadata
  BoolColumn get rated => boolean()();
  TextColumn get variant => text()();
  TextColumn get speed => text()();
  TextColumn get perf => text()();
  IntColumn get createdAt => integer()();
  IntColumn get lastMoveAt => integer()();
  TextColumn get status => text()();
  TextColumn get source => text().nullable()(); // "pool", "lobby", etc.
  TextColumn get winner => text().nullable()();

  // Game data
  TextColumn get moves => text().nullable()(); // move sequence (UCI)
  TextColumn get initialFen =>
      text().nullable()(); // Initial position (if not the standard one)
  TextColumn get pgn => text().nullable()(); // Game in PGN format
  TextColumn get lastFen => text().nullable()(); // FEN after last move
  TextColumn get lastMove => text().nullable()(); // Last move (UCI)

  //Players (white)
  TextColumn get whiteName => text().nullable()();
  IntColumn get whiteRating => integer()();
  TextColumn get whiteUserId => text().nullable()();
  IntColumn get whiteRatingDiff => integer().nullable()();
  IntColumn get whiteInaccuracy => integer().nullable()();
  IntColumn get whiteMistake => integer().nullable()();
  IntColumn get whiteBlunder => integer().nullable()();
  IntColumn get whiteAcpl => integer().nullable()();
  RealColumn get whiteAccuracy => real().nullable()();

  //Players (black)
  TextColumn get blackName => text().nullable()();
  IntColumn get blackRating => integer()();
  TextColumn get blackUserId => text().nullable()();
  IntColumn get blackRatingDiff => integer().nullable()();
  IntColumn get blackInaccuracy => integer().nullable()();
  IntColumn get blackMistake => integer().nullable()();
  IntColumn get blackBlunder => integer().nullable()();
  IntColumn get blackAcpl => integer().nullable()();
  RealColumn get blackAccuracy => real().nullable()();

  // Opening
  TextColumn get openingEco => text().nullable()();
  TextColumn get openingName => text().nullable()();
  IntColumn get openingPly => integer().nullable()();

  // Clock (time control)
  IntColumn get clockInitial =>
      integer().nullable()(); // Initial time in seconds
  IntColumn get clockIncrement => integer().nullable()(); // Increment per move
  IntColumn get clockTotalTime =>
      integer().nullable()(); // Estimated total time (initial + 40*increment)

  //Division
  IntColumn get middlePly => integer().nullable()();
  IntColumn get endPly => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
