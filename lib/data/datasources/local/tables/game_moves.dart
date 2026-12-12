import 'package:drift/drift.dart';
import 'games.dart';

@TableIndex(
  name: 'idx_game_moves_halfmove_fen',
  columns: {#gameId, #halfMove, #fenBefore},
)
@DataClassName('GameMoveDTO')
class GameMoves extends Table {
  TextColumn get gameId => text().references(Games, #id)();
  IntColumn get moveNumber => integer()();
  IntColumn get halfMove => integer()();
  TextColumn get san => text()();
  TextColumn get uci => text().nullable()();
  TextColumn get fenBefore => text().nullable()();
  IntColumn get evalBefore => integer().nullable()();
  IntColumn get evalBefore2 => integer().nullable()();
  IntColumn get evalBefore3 => integer().nullable()();
  IntColumn get evalAfter => integer().nullable()();
  IntColumn get mateBefore => integer().nullable()();
  IntColumn get mateAfter => integer().nullable()();
  IntColumn get clockCentis => integer().nullable()();
  IntColumn get clockCentisOpponent => integer().nullable()();
  IntColumn get phase => integer().nullable()();

  TextColumn get best => text().nullable()();
  TextColumn get variation => text().nullable()();
  TextColumn get judgmentName => text().nullable()();
  TextColumn get judgmentComment => text().nullable()();
  IntColumn get materialBefore3 => integer().nullable()();
  IntColumn get materialBefore2 => integer().nullable()();
  IntColumn get materialBefore => integer().nullable()();
  IntColumn get materialAfter => integer().nullable()();

  IntColumn get materialAfter2 => integer().nullable()();
  IntColumn get materialAfter3 => integer().nullable()();
  IntColumn get materialAfter4 => integer().nullable()();
  IntColumn get materialAfter5 => integer().nullable()();
  IntColumn get materialAfter6 => integer().nullable()();
  IntColumn get materialAfter7 => integer().nullable()();

  @override
  Set<Column> get primaryKey => {gameId, moveNumber, halfMove};
}
