import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';

part 'game_move_annotation.freezed.dart';
part 'game_move_annotation.g.dart';

@freezed
abstract class GameMoveAnnotation with _$GameMoveAnnotation {
  const factory GameMoveAnnotation({
    required String gameId,
    required int moveNumber,
    required int halfMove,

    bool? reviewed,

    /// Classification tags of an analyzed error, one per [MoveTagCategory].
    /// Empty when the move is not an analyzed error. Stored in its own table
    /// and attached by the repository.
    @Default(<MoveTag>{}) Set<MoveTag> tags,
    @Default(0) int timesSeen,
    @Default(0) int timesCorrect,
    @Default(0) double failRatio,
  }) = _GameMoveAnnotation;

  factory GameMoveAnnotation.fromJson(Map<String, dynamic> json) =>
      _$GameMoveAnnotationFromJson(json);
}
