import 'package:drift/drift.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
// Needed by drift_dev to resolve the table named in the foreign key below.
// ignore: unused_import
import 'package:chess_prove/data/datasources/local/tables/game_move_annotations.dart';

/// One row per (move, tag). A classified move has one tag per
/// [MoveTagCategory].
@DataClassName('GameMoveTagDTO')
@TableIndex(name: 'idx_move_tags_tag', columns: {#tag})
class GameMoveTags extends Table {
  TextColumn get gameId => text()();
  IntColumn get moveNumber => integer()();
  IntColumn get halfMove => integer()();
  TextColumn get tag => textEnum<MoveTag>()();

  @override
  Set<Column> get primaryKey => {gameId, moveNumber, halfMove, tag};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (game_id, move_number, half_move) '
        'REFERENCES game_move_annotations(game_id, move_number, half_move) '
        'ON DELETE CASCADE',
  ];
}
