import 'package:freezed_annotation/freezed_annotation.dart';
import 'player.dart';

part 'players.freezed.dart';
part 'players.g.dart';

@freezed
abstract class Players with _$Players {
  const factory Players({required Player white, required Player black}) =
      _Players;

  factory Players.fromJson(Map<String, dynamic> json) =>
      _$PlayersFromJson(json);
}
