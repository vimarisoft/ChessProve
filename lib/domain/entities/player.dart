import 'package:freezed_annotation/freezed_annotation.dart';
import 'user.dart';
import 'player_analysis.dart';

part 'player.freezed.dart';
part 'player.g.dart';

@freezed
abstract class Player with _$Player {
  const factory Player({
    User? user,
    String? name,
    required int rating,
    @JsonKey(name: 'ratingDiff') int? ratingDiff,
    PlayerAnalysis? analysis,
  }) = _Player;
  const Player._(); // 👈 essential for custom getters

  factory Player.fromJson(Map<String, dynamic> json) => _$PlayerFromJson(json);

  /// Player name (priority: user.name > name)
  String get displayName => user?.name ?? name ?? '-';
}
