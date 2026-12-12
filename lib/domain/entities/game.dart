import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/division.dart';
import 'package:chess_prove/domain/entities/player.dart';
import 'package:chess_prove/domain/entities/user.dart';

import 'players.dart';
import 'opening.dart';
import 'clock.dart';
import 'game_annotation.dart';

part 'game.freezed.dart';
part 'game.g.dart';

@freezed
abstract class Game with _$Game {
  const factory Game({
    required String id,
    required bool rated,
    required String variant,
    required String speed,
    @JsonKey(name: 'perf') required String perf,
    @JsonKey(name: 'createdAt') required int createdAt,
    @JsonKey(name: 'lastMoveAt') required int lastMoveAt,
    required String status,
    required Players players,
    String? winner,
    String? moves,
    @JsonKey(name: 'initialFen') String? initialFen,
    String? pgn, // Game in PGN format
    String? lastFen, // FEN after the last move
    String? lastMove,
    Opening? opening,
    Clock? clock,
    Division? division,
    @JsonKey(name: 'daysPerTurn') int? daysPerTurn,

    // Application metadata (not coming from the API)
    @JsonKey(includeFromJson: false, includeToJson: false)
    GameAnnotation? annotation,
  }) = _Game;
  const Game._(); // 👈 required for custom getters

  factory Game.fromJson(Map<String, dynamic> json) => _$GameFromJson(json);

  /// Returns a copy with the metadata assigned
  Game withAnnotations(GameAnnotation? annotation) =>
      copyWith(annotation: annotation);

  // Convenience getters for metadata
  bool get reviewed => annotation?.reviewed ?? false;
  bool get favorite => annotation?.favorite ?? false;
  DateTime? get reviewDate => annotation?.reviewDate;
  String? get notes => annotation?.notes;

  /// Name of the player with White
  String get whiteName => players.white.displayName;

  /// Name of the player with Black
  String get blackName => players.black.displayName;

  /// Rating of the player with White
  int get whiteRating => players.white.rating;

  /// Rating of the player with Black
  int get blackRating => players.black.rating;

  /// Game title (e.g., "Blitz • Standard")
  String get title => '$speed • $variant';

  /// Human-readable result
  String get result {
    if (winner == null) return '½-½';
    return winner == 'white' ? '1-0' : '0-1';
  }

  bool get isDraw => winner == null;
  bool get userWon {
    if (annotation?.userIsWhite == null) return false;
    if (annotation!.userIsWhite && winner == 'white' ||
        !annotation!.userIsWhite && winner == 'black') {
      return true;
    } else {
      return false;
    }
  }

  /// Create a synthetic game for trainers

  factory Game.synthetic({required bool userIsWhite}) {
    final id = '__syn__${chess_utils.getRandomString(5)}';
    final userUser = User(id: 'User', name: 'User');
    final appUser = User(id: 'App', name: 'App');
    final userPlayer = Player(user: userUser, name: userUser.name, rating: 0);
    final appPlayer = Player(user: appUser, name: appUser.name, rating: 0);
    final players = userIsWhite
        ? Players(white: userPlayer, black: appPlayer)
        : Players(white: appPlayer, black: userPlayer);

    final game = Game(
      id: id,
      rated: false,
      variant: '',
      speed: '',
      perf: '',
      createdAt: DateTime.now().millisecondsSinceEpoch,
      lastMoveAt: DateTime.now().millisecondsSinceEpoch,
      status: '',
      players: players,
      annotation: GameAnnotation(
        gameId: id,
        reviewed: false,
        openingStatsRetrieved: false,
        favorite: false,
        userId: userUser.id,
        userIsWhite: userIsWhite,
      ),
    );

    return game;
  }
}
