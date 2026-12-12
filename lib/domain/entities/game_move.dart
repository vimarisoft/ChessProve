// domain/entities/game_move.dart

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:chess_prove/domain/entities/division.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move_annotation.dart';

part 'game_move.freezed.dart';
part 'game_move.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Constants
// ─────────────────────────────────────────────────────────────────────────────

/// Centipawn value assigned to a move that leads to a forced mate.
///
/// Used by [GameMove.evalLoss] as an upper bound so that moves resulting in
/// a mating attack always sort before ordinary centipawn losses when the list
/// is ordered by severity. The value (2 000 cp = 20 pawns) is intentionally
/// larger than any realistic positional loss but still fits comfortably in a
/// 32-bit integer, which avoids overflow issues when the loss is displayed or
/// compared.
const int kMatePenaltyCp = 2000;

/// Identity of a move: game, full move and side.
typedef GameMoveKey = ({String gameId, int moveNumber, int halfMove});

// ─────────────────────────────────────────────────────────────────────────────
// GameMove
// ─────────────────────────────────────────────────────────────────────────────

/// Represents a single half-move (ply) within a chess game, together with its
/// Stockfish evaluation data and any user-added annotations.
///
/// ## Persistence
///
/// [GameMove] objects are stored in the local SQLite database via Drift. The
/// [game] field is **transient**: it is never written to the database and is
/// instead populated at repository level by joining the moves table with the
/// games table. Callers must not assume [game] is non-null unless the move was
/// loaded through a repository method that explicitly performs this join.
///
/// ## Exploration moves
///
/// Free-play branches created during the blunder-review board session are
/// represented as [GameMove.exploration] instances. These are identified by the
/// sentinel [gameId] value [_kExplorationGameId] and are **never persisted**.
/// See [isExplorationMove] for details.
///
/// ## Evaluation fields
///
/// Stockfish evaluations are stored as centipawns (1/100 of a pawn) from
/// White's perspective, following the Lichess convention:
///
/// - [evalBefore] — position evaluation *before* this move was played.
/// - [evalBefore2] — evaluation two half-moves earlier (used for opportunity
///   detection: the position was already favorable before the opponent's last
///   move).
/// - [evalAfter]  — position evaluation *after* this move was played.
/// - [mateBefore] / [mateAfter] — mate-in-N values; non-null when Stockfish
///   detects a forced checkmate sequence.
@freezed
abstract class GameMove with _$GameMove {
  const GameMove._();

  const factory GameMove({
    /// Lichess game identifier. Set to [_kExplorationGameId] for synthetic
    /// exploration moves that are not backed by a real game.
    required String gameId,

    /// Full-move number (1-based). Increments after Black's move.
    required int moveNumber,

    /// Half-move index within the full move: 0 = White just moved,
    /// 1 = Black just moved.
    required int halfMove,

    /// Standard Algebraic Notation string for this move (e.g. "Nf3", "O-O").
    required String san,

    /// Move in UCI notation (e.g. "e2e4", "e7e8q"), giving origin/destination
    /// squares directly without replaying the game. Null for moves imported
    /// before this field existed.
    String? uci,

    /// FEN of the position *before* this move was played. May be null for
    /// moves that pre-date FEN storage or for very old database records.
    String? fenBefore,

    /// Stockfish centipawn evaluation of the position *before* this move,
    /// from White's perspective. Null when Stockfish data is unavailable.
    int? evalBefore,

    /// Stockfish centipawn evaluation two half-moves before this move.
    /// Used to distinguish a missed opportunity (the position was already
    /// good before the opponent's last move) from a blunder.
    int? evalBefore2,

    /// Stockfish centipawn evaluation three half-moves before this move.
    /// Used to distinguish a real missed opportunity (the opponent own
    /// move was a blunder, not a missing opportunity)
    int? evalBefore3,

    /// Stockfish centipawn evaluation of the position *after* this move,
    /// from White's perspective. Null when Stockfish data is unavailable.
    int? evalAfter,

    /// Mate-in-N value before this move. Positive = White is mating,
    /// negative = Black is mating. Null when no forced mate exists.
    int? mateBefore,

    /// Mate-in-N value after this move. Positive = White is mating,
    /// negative = Black is mating. Null when no forced mate exists.
    int? mateAfter,

    /// Remaining clock time in centiseconds at the moment this move was played.
    /// Null when clock data was not recorded in the PGN.
    int? clockCentis,

    /// Remaining clock time in centiseconds for the opponent at the moment
    /// this move was played.
    /// Null when clock data was not recorded in the PGN.
    int? clockCentisOpponent,

    /// UCI notation of the best move Stockfish found for this position
    /// (e.g. "e2e4", "g1f3"). Null when Stockfish data is unavailable.
    String? best,

    /// Principal variation (PV) string returned by Stockfish after the
    /// best move. Contains a sequence of UCI moves separated by spaces.
    String? variation,

    /// Lichess judgment category name for this move (e.g. "Blunder",
    /// "Mistake", "Inaccuracy"). Null when no judgment was assigned.
    String? judgmentName,

    /// Human-readable comment attached to the Lichess judgment. Null when
    /// no judgment comment was provided in the PGN.
    String? judgmentComment,

    /// Material balance after the move 3 half-moves before this one (i.e., after our opponent's move
    /// two turns ago), from White's perspective in centipawns.
    /// Null if the position does not exist (e.g., too early in the game).
    int? materialBefore3,

    /// Material balance after the move 2 half-moves before this one (i.e., after our own previous move),
    /// from White's perspective in centipawns.
    /// Null if the position does not exist.
    int? materialBefore2,

    /// Material balance just before this move (after the opponent's last move),
    /// from White's perspective in centipawns.
    int? materialBefore,

    /// Material balance immediately after this move, from White's perspective in centipawns.
    int? materialAfter,

    /// Material balance after the opponent's reply to this move (1 half-move later),
    /// from White's perspective in centipawns.
    int? materialAfter2,

    /// Material balance after our next move (2 half-moves later),
    /// from White's perspective in centipawns.
    int? materialAfter3,

    /// Material balance after the opponent's second move (3 half-moves later),
    /// from White's perspective in centipawns.
    int? materialAfter4,

    /// Material balance after our second move after the blunder (4 half-moves later),
    /// from White's perspective in centipawns.
    int? materialAfter5,

    /// Material balance after the opponent's third move (5 half-moves later),
    /// from White's perspective in centipawns.
    int? materialAfter6,

    /// Material balance after our third move after the blunder (6 half-moves later),
    /// from White's perspective in centipawns.
    int? materialAfter7,

    /// User-defined annotation for this move, covering the blunder /
    /// opportunity flags and the reviewed status. Replaces the former
    /// separate `isBlunder` and `reviewed` boolean fields.
    GameMoveAnnotation? gameMoveAnnotation,

    /// Game phase (opening/middle/end) this move was played in, derived once
    /// at import time from the parent game's [Division]. Null for moves
    /// created outside the import flow (e.g. [GameMove.exploration]) or
    /// legacy rows imported before this field existed.
    GamePhase? phase,

    /// The full [Game] this move belongs to. **Transient** — not persisted
    /// in the database. Populated at repository level when needed.
    Game? game,
  }) = _GameMove;

  factory GameMove.fromJson(Map<String, dynamic> json) =>
      _$GameMoveFromJson(json);

  // ── Factory: exploration move ─────────────────────────────────────────────

  /// Creates a synthetic [GameMove] for free-exploration branches.
  ///
  /// These moves are **never persisted** — they exist only in memory while the
  /// user is exploring positions freely after solving a blunder puzzle.
  ///
  /// [gameId] is set to [_kExplorationGameId] so callers can detect synthetic
  /// moves via [isExplorationMove]. All optional fields default to null because
  /// exploration moves carry no evaluation data or annotations.
  ///
  /// ### Parameters
  /// - [san]        : SAN string of the move (e.g. "Nf3", "e4", "O-O").
  /// - [moveNumber] : Full-move counter taken from the position before the move.
  /// - [halfMove]   : 0 = White just moved, 1 = Black just moved.
  factory GameMove.exploration({
    required String san,
    required int moveNumber,
    required int halfMove,
  }) => GameMove(
    // Sentinel value — never used as a real Lichess game ID.
    gameId: _kExplorationGameId,
    moveNumber: moveNumber,
    halfMove: halfMove,
    san: san,
    // All evaluation / annotation fields intentionally null: exploration
    // moves have no Stockfish data or persistence.
  );

  // ── Sentinel constant ─────────────────────────────────────────────────────

  /// Sentinel [gameId] used exclusively by [GameMove.exploration] to mark
  /// moves that were created during free-exploration and are never persisted.
  static const String _kExplorationGameId = '__exploration__';

  // ── Computed properties ───────────────────────────────────────────────────

  /// Returns `true` when this move was created by [GameMove.exploration] and
  /// exists only in memory as part of a free-play branch.
  ///
  /// Useful for:
  /// - Skipping persistence logic in repositories.
  /// - Hiding eval/annotation UI in the navigator for synthetic moves.
  /// - Filtering exploration moves out of any analytics or review flows.
  bool get isExplorationMove => gameId == _kExplorationGameId;

  /// Returns `true` when White made this move (halfMove == 0).
  bool get isWhiteMove => halfMove == 0;

  /// Returns `true` when Black made this move (halfMove == 1).
  bool get isBlackMove => halfMove == 1;

  /// Returns `true` when the move was made by the user's side.
  ///
  /// [isUserWhite] should be derived from the [Game.userColor] field of the
  /// parent game (true = user played White in that game).
  bool isUserMove(bool isUserWhite) =>
      (isUserWhite && halfMove == 0) || (!isUserWhite && halfMove == 1);

  /// Ply count (half-moves played) immediately after this move. Matches the
  /// convention used by [Division]: White's 1st move → 1, Black's 1st → 2, etc.
  int get ply => (moveNumber - 1) * 2 + halfMove + 1;

  ///  Identity of this move, usable as a set element or provider argument.
  GameMoveKey get key =>
      (gameId: gameId, moveNumber: moveNumber, halfMove: halfMove);
  // ── Evaluation loss ───────────────────────────────────────────────────────

  /// Centipawn loss caused by this move, expressed as a non-negative integer.
  ///
  /// "Loss" is defined as how much the evaluation dropped for the side that
  /// made the move, regardless of color:
  ///
  /// - For a **White** move: `evalBefore − evalAfter` (a positive value means
  ///   the position got worse for White after the move).
  /// - For a **Black** move: `evalAfter − evalBefore` (a positive value means
  ///   the position got better for White, i.e. worse for Black, after the move).
  ///
  /// ## Mate handling
  ///
  /// When the position transitions into or out of a forced-mate sequence,
  /// centipawn deltas lose their meaning. In that case [kMatePenaltyCp] is
  /// returned so that moves resulting in a mating attack always sort before
  /// ordinary centipawn losses when the list is ordered by severity.
  ///
  /// Specifically, [kMatePenaltyCp] is returned when:
  /// - [mateAfter] is non-null (the move *leads to* a forced mate).
  /// - [mateBefore] is non-null (the move *misses* a forced mate that was
  ///   already available).
  ///
  /// ## Null safety
  ///
  /// Returns `0` when either [evalBefore] or [evalAfter] is null, which
  /// typically means Stockfish data was not available for this move.
  int get evalLoss {
    // Mate cases: assign a fixed large penalty regardless of centipawn values.
    if (mateAfter != null || mateBefore != null) return kMatePenaltyCp;

    final before = evalBefore;
    final after = evalAfter;

    // No evaluation data available — treat as zero loss.
    if (before == null || after == null) return 0;

    // Compute the drop in evaluation for the side that moved.
    // White moves: evaluation should increase (or stay) if the move is good.
    // Black moves: evaluation should decrease (or stay) if the move is good.
    final delta = isWhiteMove ? before - after : after - before;

    // A negative delta means the move actually improved the position; clamp
    // to 0 so the loss is always non-negative.
    return delta < 0 ? 0 : delta;
  }

  /// Evaluation to use in place of a forced mate: ±[kMatePenaltyCp], signed
  /// from White's perspective (positive mate = White is mating).
  int? get evalAfterWithMateAsCp {
    if (mateAfter == null) return evalAfter;

    return mateAfter! > 0 ? kMatePenaltyCp : -kMatePenaltyCp;
  }
  // ── Annotation helpers ────────────────────────────────────────────────────

  /// Returns a copy of this move with the given [annotation] applied.
  ///
  /// Convenience wrapper around [copyWith] that expresses intent clearly at
  /// call sites (repository enrichment, review status updates).
  GameMove withAnnotations(GameMoveAnnotation? annotation) =>
      copyWith(gameMoveAnnotation: annotation);

  GameMove withGame(Game? game) => copyWith(game: game);
}

enum JudgmentCategory {
  blunder,
  mistake,
  inaccuracy,
  good,
  excellent,
  best,
  other; // For unexpected values

  String get apiName {
    switch (this) {
      case JudgmentCategory.blunder:
        return 'Blunder';
      case JudgmentCategory.mistake:
        return 'Mistake';
      case JudgmentCategory.inaccuracy:
        return 'Inaccuracy';
      case JudgmentCategory.good:
        return 'Good';
      case JudgmentCategory.excellent:
        return 'Excellent';
      case JudgmentCategory.best:
        return 'Best';
      case JudgmentCategory.other:
        return 'Other';
    }
  }

  static JudgmentCategory fromString(String? value) {
    if (value == null) return JudgmentCategory.other;
    switch (value.toLowerCase()) {
      case 'blunder':
        return JudgmentCategory.blunder;
      case 'mistake':
        return JudgmentCategory.mistake;
      case 'inaccuracy':
        return JudgmentCategory.inaccuracy;
      case 'good':
        return JudgmentCategory.good;
      case 'excellent':
        return JudgmentCategory.excellent;
      case 'best':
        return JudgmentCategory.best;
      default:
        return JudgmentCategory
            .other; // For values like 'bookMove', 'great', etc.
    }
  }
}
