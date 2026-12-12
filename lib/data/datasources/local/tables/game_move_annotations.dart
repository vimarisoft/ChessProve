import 'package:drift/drift.dart';
// ignore: unused_import
import 'package:chess_prove/data/datasources/local/tables/game_moves.dart';

@DataClassName('GameMoveAnnotationDTO')
class GameMoveAnnotations extends Table {
  TextColumn get gameId => text()(); // ← sin .references(Games, #id)
  IntColumn get moveNumber => integer()();
  IntColumn get halfMove => integer()();

  BoolColumn get isBlunder => boolean().withDefault(const Constant(false))();
  BoolColumn get reviewed => boolean().withDefault(const Constant(false))();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isLostOpportunity =>
      boolean().withDefault(const Constant(false))();
  IntColumn get isHangingPieceIn => integer().nullable()();
  IntColumn get timesSeen => integer().withDefault(const Constant(0))();
  IntColumn get timesCorrect => integer().withDefault(const Constant(0))();
  // Precomputed fail ratio: (timesSeen - timesCorrect) / timesSeen.
  // Stored as REAL to avoid integer truncation. Default 0.0 means
  // "never seen" positions sort last under ORDER BY fail_ratio DESC,
  // which is the desired behavior for the orderMostFailed ordering.
  RealColumn get failRatio => real().withDefault(const Constant(0.0))();
  @override
  Set<Column> get primaryKey => {gameId, moveNumber, halfMove};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (game_id, move_number, half_move) REFERENCES game_moves(game_id, move_number, half_move) ON DELETE CASCADE',
    'CHECK (fail_ratio >= 0.0 AND fail_ratio <= 1.0)',
  ];
  /* alternatively
// Declarative definition of the composite foreign key
@ForeignKey(
references: GameMoves,
columns: [gameId, moveNumber, halfMove],
referencedColumns: [GameMoves.id, GameMoves.moveNumber, GameMoves.halfMove],
onDelete: KeyAction.cascade,
)
*/
}
