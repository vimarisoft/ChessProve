/// Lightweight summary of a Lichess game obtained from the NDJSON index endpoint.
///
/// This entity contains only the essential fields needed to determine if a game
/// should be fully imported. It is used to scan the player's game history
/// without downloading complete PGN/move data.
class GameIndexEntry {
  /// The unique Lichess game identifier.
  final String id;

  /// Timestamp (milliseconds since epoch) when the game was created.
  final int createdAt;

  /// Timestamp (milliseconds since epoch) of the last move played.
  final int lastMoveAt;

  /// Username of the white player as it appears in the game.
  final String? whiteUsername;

  /// Username of the black player as it appears in the game.
  final String? blackUsername;

  /// Lichess user ID of the white player (if the player is registered).
  final String? whiteUserId;

  /// Lichess user ID of the black player (if the player is registered).
  final String? blackUserId;

  /// Whether the game affects player ratings.
  final bool rated;

  /// Game variant (e.g., 'standard', 'chess960').
  final String variant;

  /// Time control speed (e.g., 'blitz', 'rapid').
  final String speed;

  /// Final status of the game (e.g., 'mate', 'resign', 'timeout').
  final String status;

  /// Winner's color ('white', 'black') or null for draws/unknown.
  final String? winner;

  GameIndexEntry({
    required this.id,
    required this.createdAt,
    required this.lastMoveAt,
    this.whiteUsername,
    this.blackUsername,
    this.whiteUserId,
    this.blackUserId,
    required this.rated,
    required this.variant,
    required this.speed,
    required this.status,
    this.winner,
  });

  /// Constructs an instance from a JSON map as returned by the Lichess NDJSON stream.
  factory GameIndexEntry.fromJson(Map<String, dynamic> json) {
    final players = json['players'] as Map<String, dynamic>? ?? {};
    final white = players['white'] as Map<String, dynamic>? ?? {};
    final black = players['black'] as Map<String, dynamic>? ?? {};

    return GameIndexEntry(
      id: json['id'] as String,
      createdAt: json['createdAt'] as int? ?? 0,
      lastMoveAt: json['lastMoveAt'] as int? ?? 0,
      whiteUsername: white['name'] as String?,
      blackUsername: black['name'] as String?,
      whiteUserId: white['user']?['id'] as String?,
      blackUserId: black['user']?['id'] as String?,
      rated: json['rated'] as bool? ?? false,
      variant: json['variant'] as String? ?? 'standard',
      speed: json['speed'] as String? ?? '',
      status: json['status'] as String? ?? '',
      winner: json['winner'] as String?,
    );
  }
}
