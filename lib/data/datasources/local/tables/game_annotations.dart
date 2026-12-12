import 'package:drift/drift.dart';

@TableIndex(
  name: 'idx_game_annotations_color',
  columns: {#gameId, #userIsWhite},
)
@DataClassName('GameAnnotationDTO')
class GameAnnotations extends Table {
  TextColumn get gameId => text()();
  BoolColumn get reviewed => boolean().withDefault(const Constant(false))();
  BoolColumn get openingStatsRetrieved =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get reviewDate => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get userId => text()(); // user identifier (nickname)
  BoolColumn get userIsWhite => boolean()(); // true if played with white pieces
  TextColumn get userNameAtTime => text().nullable()(); // optional

  @override
  Set<Column> get primaryKey => {gameId};
}
