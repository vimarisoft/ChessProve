import 'package:freezed_annotation/freezed_annotation.dart';

part 'game_annotation.freezed.dart';
part 'game_annotation.g.dart';

@freezed
abstract class GameAnnotation with _$GameAnnotation {
  const factory GameAnnotation({
    required String gameId,
    required bool reviewed,
    required bool openingStatsRetrieved,
    required bool favorite,
    DateTime? reviewDate,
    String? notes,
    required String userId,
    required bool userIsWhite,
    String? userNameAtTime,
  }) = _GameAnnotation;

  factory GameAnnotation.fromJson(Map<String, dynamic> json) =>
      _$GameAnnotationFromJson(json);

  /// Constructor for new metadata  (default values)
  factory GameAnnotation.initial(
    String gameId,
    String userId,
    bool userIsWhite, {
    String? userNameAtTime,
  }) {
    return GameAnnotation(
      gameId: gameId,
      reviewed: false,
      openingStatsRetrieved: false,
      favorite: false,
      reviewDate: null,
      notes: null,
      userId: userId,
      userIsWhite: userIsWhite,
      userNameAtTime: userNameAtTime,
    );
  }
}
