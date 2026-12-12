import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_annotation.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/player.dart';
import 'package:chess_prove/domain/entities/user.dart';
import 'package:chess_prove/domain/repositories/database_repository.dart';
import 'package:chess_prove/domain/repositories/lichess_api_repository.dart';
import 'package:chess_prove/domain/services/enrich_game_moves.dart';
import 'package:chess_prove/domain/use_cases/games/classify_blunders_use_case.dart';
import 'package:chess_prove/domain/use_cases/games/import_games_params.dart';
import 'package:chess_prove/domain/use_cases/games/import_opening_move_stats_use_case.dart';
import 'package:flutter/foundation.dart';

/// Enabled with `--dart-define=ANONYMIZE_IMPORT=true`. Being a compile-time
/// constant, the anonymizing code is removed from builds that leave it off.
const kAnonymizeImport = bool.fromEnvironment('ANONYMIZE_IMPORT');

/// Imports games from Lichess into the local database.
///
/// Domain-layer use case: it depends only on repository interfaces and other
/// use cases, so it can be tested with fakes.
///
/// [call] works in four steps:
/// 1. Validates the params, including the [kMaxImportGames] limit.
/// 2. Builds one query anchored to the games already stored and fetches it
///    in a single request (the repository parses it off the UI thread).
/// 3. Drops the games that are already stored.
/// 4. Saves the rest one by one, the game closest to the stored data first,
///    so an interrupted import never leaves a gap: [ImportMode.older] saves
///    newest first, the other modes oldest first.
class ImportGamesFromLichessUseCase {
  /// Minimum time between two [call] progress callbacks.
  static const _progressInterval = Duration(milliseconds: 250);

  final LichessApiRepository apiRepo;
  final DatabaseRepository databaseRepo;

  /// Classifies the blunders of each game right after its moves are saved.
  final ClassifyBlundersUseCase detectBlundersUseCase;

  final ImportOpeningMoveStatsUseCase importOpeningMoveStatsUseCase;

  ImportGamesFromLichessUseCase({
    required this.apiRepo,
    required this.databaseRepo,
    required this.detectBlundersUseCase,
    required this.importOpeningMoveStatsUseCase,
  });

  /// Imports the games described by [params] and returns how many were saved.
  ///
  /// - [onProgress] receives `(saved, total)`: once with `saved == 0` when the
  ///   download is done, then at most every 250 ms and after the last game.
  /// - [onComplete] receives the games saved in this call.
  /// - [onError] receives the error message; the error is also rethrown.
  ///
  /// Throws [ImportLimitExceededException] when more than [kMaxImportGames]
  /// games are requested, and [ArgumentError] for inconsistent [params].
  /// The repository throws `RateLimitException` (HTTP 429) or `ApiException`.
  Future<int> call(
    ImportGamesParams params, {
    void Function(int saved, int total)? onProgress,
    void Function(List<Game> importedGames)? onComplete,
    void Function(String error)? onError,
  }) async {
    try {
      params.validate();

      final existingIds = await databaseRepo.getGameIdsForUser(params.username);
      final query = _buildQuery(
        params,
        newestStoredMs: await _storedTimestamp(params.username, newest: true),
        oldestStoredMs: await _storedTimestamp(params.username, newest: false),
      );

      final fetched = await apiRepo.getUserGames(params.username, query);
      if (params.mode == ImportMode.dateRange &&
          fetched.length > kMaxImportGames) {
        throw const ImportLimitExceededException();
      }

      // The anchor game itself can be part of the response.
      final newGames = [
        for (final tuple in fetched)
          if (!existingIds.contains(tuple.$1.id)) tuple,
      ];
      if (newGames.isEmpty) {
        onComplete?.call(const []);
        return 0;
      }

      final oldestFirst = params.mode != ImportMode.older;
      newGames.sort((a, b) {
        final cmp = a.$1.createdAt.compareTo(b.$1.createdAt);
        return oldestFirst ? cmp : -cmp;
      });

      onProgress?.call(0, newGames.length);
      final clock = Stopwatch()..start();
      var lastReport = Duration.zero;
      for (final (index, (game, moves)) in newGames.indexed) {
        await _saveGame(game, moves, params.username);

        final saved = index + 1;
        if (saved == newGames.length ||
            clock.elapsed - lastReport >= _progressInterval) {
          lastReport = clock.elapsed;
          onProgress?.call(saved, newGames.length);
        }
        // Gives the UI a chance to render a frame between games.
        await Future<void>.delayed(Duration.zero);
      }

      onComplete?.call([for (final tuple in newGames) tuple.$1]);
      return newGames.length;
    } catch (e, stack) {
      debugPrint('[ImportGamesFromLichessUseCase] Error: $e\n$stack');
      onError?.call(e.toString());
      rethrow;
    }
  }

  /// Maps [params] and the stored boundaries to a Lichess query.
  ///
  /// | Mode      | Stored games | Query                                  |
  /// |-----------|--------------|----------------------------------------|
  /// | newer     | yes          | `after(newest)`: N games just after it |
  /// | newer     | no           | `mostRecent`: the N latest on account  |
  /// | older     | yes          | `before(oldest - 1)`: N just before it |
  /// | older     | no           | `oldest`: the N oldest on account      |
  /// | dateRange | any          | `inRange`, capped to detect big ranges |
  LichessGamesQuery _buildQuery(
    ImportGamesParams params, {
    required int? newestStoredMs,
    required int? oldestStoredMs,
  }) {
    switch (params.mode) {
      case ImportMode.newer:
        return newestStoredMs == null
            ? LichessGamesQuery.mostRecent(params.count)
            : LichessGamesQuery.after(
                sinceMs: newestStoredMs,
                count: params.count,
              );
      case ImportMode.older:
        // One millisecond before the anchor, so the anchor is not repeated.
        return oldestStoredMs == null
            ? LichessGamesQuery.oldest(params.count)
            : LichessGamesQuery.before(
                untilMs: oldestStoredMs - 1,
                count: params.count,
              );
      case ImportMode.dateRange:
        // validate() guarantees both dates. One game above the limit is
        // enough to know the window is too big.
        return LichessGamesQuery.inRange(
          sinceMs: params.startDate!.millisecondsSinceEpoch,
          //endDate is inclusive, hour:min is 00:00, so we need to add one day
          untilMs: params.endDate!
              .add(Duration(days: 1))
              .millisecondsSinceEpoch,
          max: kMaxImportGames,
        );
    }
  }

  /// `createdAt` of the newest (or oldest) stored game of [username], or
  /// `null` when there are none.
  Future<int?> _storedTimestamp(String username, {required bool newest}) async {
    final games = await databaseRepo.getGamesForUser(
      username,
      limit: 1,
      orderByNewest: newest,
    );
    return games.isEmpty ? null : games.first.createdAt;
  }

  /// Saves [game] with its enriched [moves] and classifies its blunders from
  /// the moves in memory, without reading them back from the database.
  Future<void> _saveGame(
    Game game,
    List<GameMove> moves,
    String username,
  ) async {
    if (kAnonymizeImport) {
      game = game.copyWith(id: chess_utils.getRandomString(7));
    }
    final annotation = _buildAnnotation(game, username);

    // Moves carry their game, as when they are loaded from the database.
    final gameWithAnnotation = game.withAnnotations(annotation);
    final enriched = [
      for (final move in enrichGameMoves(game, moves))
        kAnonymizeImport
            ? move.withGame(gameWithAnnotation).copyWith(gameId: game.id)
            : move.withGame(gameWithAnnotation),
    ];
    await databaseRepo.saveFullGameData(
      game: kAnonymizeImport ? _anonymize(game, username) : game,
      annotation: annotation,
      moves: enriched,
      fensBefore: [for (final move in enriched) move.fenBefore!],
      postSave: () => detectBlundersUseCase.classifyAndSave(
        game.id,
        enriched,
        isUserWhite: annotation.userIsWhite,
        clock: game.clock,
      ),
    );
  }

  Game _anonymize(Game game, String username) {
    final userId = 'userId';
    final opponentId = 'opponentId';
    final userIsWhite = game.players.white.user?.id == username;
    final userUser = User(id: userId, name: userId);
    final appUser = User(id: opponentId, name: opponentId);
    final userPlayer = Player(
      user: userUser,
      name: userUser.name,
      rating: 1500,
    );
    final appPlayer = Player(user: appUser, name: appUser.name, rating: 1500);
    return game.copyWith(
      players: game.players.copyWith(
        white: userIsWhite ? userPlayer : appPlayer,
        black: userIsWhite ? appPlayer : userPlayer,
      ),
    );
  }

  bool _equalsIgnoreCase(String? a, String? b) =>
      a != null &&
      b != null &&
      a.trim().toLowerCase() == b.trim().toLowerCase();

  /// Default annotation of [game] recording which color [username] played.
  /// Matches the Lichess account name or the display name, since the API may
  /// return a different casing.
  GameAnnotation _buildAnnotation(Game game, String username) {
    final white = game.players.white;
    final black = game.players.black;
    final isWhite =
        _equalsIgnoreCase(white.user?.name, username) ||
        _equalsIgnoreCase(white.name, username);
    final isBlack =
        _equalsIgnoreCase(black.user?.name, username) ||
        _equalsIgnoreCase(black.name, username);

    if (!isWhite && !isBlack) {
      // Should not happen for a user-scoped endpoint; do not abort the batch.
      debugPrint(
        '[ImportGamesFromLichessUseCase] Warning: user "$username" not '
        'found in game ${game.id}. Defaulting to black.',
      );
    }

    final player = isWhite ? white : black;
    return GameAnnotation(
      gameId: game.id,
      reviewed: false,
      openingStatsRetrieved: false,
      favorite: false,
      userId: username,
      userIsWhite: isWhite,
      userNameAtTime: isWhite || isBlack
          ? player.user?.name ?? player.name
          : null,
    );
  }
}
