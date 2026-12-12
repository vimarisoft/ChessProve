import 'dart:math';

import 'package:chessground/chessground.dart' show ValidMoves;
import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

import '../../../domain/entities/game_move.dart';

/// Pure chess helper functions with no state and no Flutter dependencies.
/// Shared by all board-related notifiers across features.

// ── Position replay ─────────────────────────────────────────────────────────

/// Returns the FEN after replaying [moves][0..[index]] from [initialFen]
/// (standard position if omitted). Pass -1 to get the initial FEN.
///
/// Kept for call sites that only need a single isolated position; prefer
/// [replayGame] when enriching every half-move of a game, since this
/// re-parses the game from scratch on every call.
String fenAfterIndex(int index, List<GameMove> moves, {String? initialFen}) {
  var chess = initialFen != null
      ? Chess.fromSetup(Setup.parseFen(initialFen))
      : Chess.fromSetup(Setup.standard);
  if (index < 0) return chess.fen;
  for (var i = 0; i <= index && i < moves.length; i++) {
    final mv = chess.parseSan(moves[i].san);
    if (mv == null) break;
    chess = chess.play(mv) as Chess;
  }
  return chess.fen;
}

String getRandomString(int length) {
  const chars =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  return String.fromCharCodes(
    List.generate(
      length,
      (index) => chars.codeUnitAt(Random().nextInt(chars.length)),
    ),
  );
}

/// Result of replaying a single half-move: the resulting FEN and the move
/// in UCI notation (e.g. "e2e4", "e7e8q" for promotions).
typedef ReplayStep = ({String fenAfter, String uci});

/// Replays [moves] once from [initialFen] (standard position if omitted)
/// and returns one [ReplayStep] per half-move, in game order.
///
/// This is the preferred entry point for enriching a whole game: it walks
/// the move list a single time instead of re-parsing from the start for
/// every index, which [fenAfterIndex] would do if called in a loop.
///
/// Stops early (fewer steps than [moves]) if a SAN token fails to parse.
List<ReplayStep> replayGame(List<GameMove> moves, {String? initialFen}) =>
    replaySans([for (final move in moves) move.san], initialFen: initialFen);

/// Replays the SAN tokens in [sans] from [initialFen] (standard position if
/// omitted) and returns one [ReplayStep] per half-move.
///
/// Stops early (fewer steps than [sans]) if a token fails to parse.
List<ReplayStep> replaySans(List<String> sans, {String? initialFen}) {
  var chess = initialFen != null
      ? Chess.fromSetup(Setup.parseFen(initialFen))
      : Chess.fromSetup(Setup.standard);

  final steps = <ReplayStep>[];
  for (final san in sans) {
    final mv = chess.parseSan(san);
    if (mv == null) break;
    final uci = mv.uci;
    chess = chess.play(mv) as Chess;
    steps.add((fenAfter: chess.fen, uci: uci));
  }
  return steps;
}

/// Returns the FEN of the position immediately before [target] is played.
/// Uses [target.fenBefore] if already stored, otherwise replays the game
/// from [initialFen] (standard position if omitted).
String computeFenBefore(
  GameMove target,
  List<GameMove> allMoves, {
  String? initialFen,
}) {
  final stored = target.fenBefore;
  if (stored != null) return stored;
  final index = allMoves.indexWhere(
    (m) => m.moveNumber == target.moveNumber && m.halfMove == target.halfMove,
  );
  final end = index < 0 ? allMoves.length : index;
  return fenAfterIndex(end - 1, allMoves, initialFen: initialFen);
}

/// Returns the dartchess [Move] that [target] represents (used to draw the
/// blunder arrow), or null if it cannot be parsed.
Move? computeArrow(
  GameMove target,
  List<GameMove> allMoves, {
  String? initialFen,
}) {
  try {
    final fen = computeFenBefore(target, allMoves, initialFen: initialFen);
    return Chess.fromSetup(Setup.parseFen(fen)).parseSan(target.san);
  } catch (_) {
    return null;
  }
}

/// Parses the best-move alternative from [gameMove.best] or the first move
/// of [gameMove.variation]. Returns null if neither is available.
Move? parseBestMove(GameMove gameMove, String fen) {
  try {
    final chess = Chess.fromSetup(Setup.parseFen(fen));
    if (gameMove.best != null && gameMove.best!.isNotEmpty) {
      final move = chess.parseSan(gameMove.best!);
      if (move != null) return move;
    }
    if (gameMove.variation != null && gameMove.variation!.isNotEmpty) {
      final parts = gameMove.variation!.split(' ');
      if (parts.isNotEmpty) {
        final move = chess.parseSan(parts.first);
        if (move != null) return move;
      }
    }
    return null;
  } catch (_) {
    return null;
  }
}

// ── Move application ──────────────────────────────────────────────────────

/// Returns the FEN that results from applying [uci] (e.g. "e2e4", "e7e8q")
/// to [fen]. Returns null if the move is illegal or the FEN/UCI is invalid.
String? fenAfterMove(String fen, String uci) {
  try {
    final chess = Chess.fromSetup(Setup.parseFen(fen));
    final move = parseUci(uci);

    if (move == null) return null;
    if (!chess.isLegal(move)) return null;
    return chess.play(move).fen;
  } catch (_) {
    return null;
  }
}

/// Returns true if [fen] represents a checkmate position.
///
/// Used to short-circuit move evaluation: a move that delivers mate is by
/// definition never a blunder and has no legal reply to evaluate against.
bool isCheckmateFen(String fen) {
  final chess = Chess.fromSetup(Setup.parseFen(fen));
  return chess.isCheckmate;
}

/// Converts a UCI string (e.g. "e2e4", "e7e8q") to SAN (e.g. "e4", "e8=Q")
/// in the context of [fen]. Returns null if illegal or parsing fails.
///
/// In dartchess 0.11.x, [Position.makeSan] returns a record `(Position, String)`.
/// We destructure it and return only the SAN string.
String? uciToSan(String fen, String uci) {
  try {
    final chess = Chess.fromSetup(Setup.parseFen(fen));
    final move = parseUci(uci);
    if (move == null) return null;
    if (!chess.isLegal(move)) return null;
    final (_, san) = chess.makeSan(move);
    return san;
  } catch (_) {
    return null;
  }
}

/// Converts a UCI move line (e.g. "e2e4 e7e5 g1f3") into a SAN string with move
/// numbers (e.g. "1. e4 e5 2. Nf3"). If the starting position has Black to move,
/// the first move is shown as "1... e5". Returns `null` if any move is illegal
/// or cannot be parsed.
///
/// Uses the existing [uciToSan] logic internally (via [Chess] and [parseUci]).
String? uciLineToSan(String fen, String uciLine) {
  try {
    var chess = Chess.fromSetup(Setup.parseFen(fen));
    final moves = uciLine
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    final buffer = StringBuffer();

    for (final uci in moves) {
      final move = parseUci(uci);
      if (move == null) return null;
      if (!chess.isLegal(move)) return null;

      final moveNumber = chess.fullmoves; // ✅ fullmoves, not fullMoveNumber
      final isWhiteTurn = chess.turn == Side.white;

      // Build the SAN string with appropriate prefix
      if (buffer.isEmpty) {
        if (isWhiteTurn) {
          buffer.write('$moveNumber. ${chess.makeSan(move).$2}');
        } else {
          buffer.write('$moveNumber... ${chess.makeSan(move).$2}');
        }
      } else {
        if (isWhiteTurn) {
          buffer.write(' $moveNumber. ${chess.makeSan(move).$2}');
        } else {
          buffer.write(' ${chess.makeSan(move).$2}');
        }
      }

      // Apply the move (immutable)
      chess = chess.play(move) as Chess;
    }

    return buffer.toString();
  } catch (_) {
    return null;
  }
}
// ── Chessground compatibility ─────────────────────────────────────────────

/// Builds the [ValidMoves] map expected by chessground from [pos.legalMoves].
///
/// dartchess encodes castling as king-takes-own-rook (Chess960 style, e.g.
/// e1→h1). Chessground expects the standard king destination (e1→g1), so
/// castling destinations are remapped here.

ValidMoves buildValidMoves(Position pos) {
  final kingSquare = pos.board.kingOf(pos.turn);
  final result = <Square, Set<Square>>{}; // Empty mutable Map

  for (final entry in pos.legalMoves.entries) {
    final destinations = <Square>{}; // Empty mutable Set
    for (final dest in entry.value.squares) {
      Square finalDest = dest;
      // castling remap(Chess960)
      if (kingSquare != null &&
          entry.key == kingSquare &&
          pos.board.pieceAt(dest)?.color == pos.turn &&
          pos.board.pieceAt(dest)?.role == Role.rook) {
        finalDest = _castlingDest(entry.key, dest);
      }
      destinations.add(finalDest);
    }
    result[entry.key] = destinations;
  }

  return result;
}

Chess positionFromFen(String fen) {
  return Chess.fromSetup(Setup.parseFen(fen));
}

ValidMoves buildValidMovesFromFen(String fen) {
  Position pos = Chess.fromSetup(Setup.parseFen(fen));
  return buildValidMoves(pos);
}

/// Square of the side-to-move's king when it is in check, or `null`
/// otherwise. Matches the shape chessground's `GameData.kingSquareInCheck`
/// expects for drawing the check highlight (chessground 10+ no longer takes
/// a plain `isCheck` boolean).
Square? kingSquareInCheck(Position pos) =>
    pos.isCheck ? pos.board.kingOf(pos.turn) : null;

// ── Move helpers ──────────────────────────────────────────────────────────

/// Returns the origin square of any [Move] subtype.
Square moveFrom(Move move) {
  if (move is NormalMove) return move.from;
  return move.to; // DropMove has no origin — fall back to destination
}

/// Compares two [Move]s for equality of origin, destination, and — for
/// [NormalMove]s — promotion piece.
///
/// Two moves are considered the same move only if they share both the
/// origin and destination square, and, when both are [NormalMove]s, the
/// same promotion choice. A promotion to one piece is treated as a
/// different move from a promotion to another (e.g. e8=Q and e8=N are not
/// the same move despite sharing origin and destination).
bool sameMove(Move a, Move b, Position p) {
  final nA = a is NormalMove ? p.normalizeMove(a) : a;
  final nB = b is NormalMove ? p.normalizeMove(b) : b;

  if (moveFrom(nA) != moveFrom(b)) return false;
  if (nA.to != nB.to) return false;
  final promoA = a is NormalMove ? a.promotion : null;
  final promoB = b is NormalMove ? b.promotion : null;
  return promoA == promoB;
}

/// Extracts move information from a FEN string.
///
/// [fen] - The FEN string representing a chess position.
///
/// Returns a tuple of (fullMoveNumber, halfMoveNumber, sideThatMoved).
/// Returns null if no move has been made yet (starting position).
///
/// Example:
/// ```dart
/// final (moveNum, halfMove, side) = getMoveInfo(fen);
/// // After 1. e4: (1, 1, Side.white)
/// // After 1... e5: (1, 2, Side.black)
/// // After 2. Nf3: (2, 3, Side.white)
/// ```
(int, int, Side)? getMoveInfo(String fen) {
  final setup = Setup.parseFen(fen);
  final position = Chess.fromSetup(setup);

  // Starting position - no moves made yet
  if (position.fullmoves == 1 && position.turn == Side.white) {
    return null;
  }

  // Calculate half-move count (plies)
  final halfMoveNumber = position.turn == Side.white
      ? (position.fullmoves - 1) *
            2 // White to move = even plies
      : (position.fullmoves - 1) * 2 + 1; // Black to move = odd plies

  // Determine who made the last move
  final sideThatMoved = position.turn == Side.white
      ? Side
            .black // White to move means Black just moved
      : Side.white; // Black to move means White just moved

  // Calculate full move number (1-indexed)
  final fullMoveNumber = sideThatMoved == Side.white
      ? (halfMoveNumber ~/ 2) +
            1 // White's moves: 1, 2, 3...
      : halfMoveNumber ~/ 2; // Black's moves: 1, 2, 3...

  return (fullMoveNumber, halfMoveNumber, sideThatMoved);
}

/// Converts a FEN string to a formatted move notation string.
///
/// [fen] - The FEN string representing a chess position.
///
/// Returns "1." for White's last move or "1..." for Black's last move.
/// Returns null if no move has been made yet.
///
/// Example:
/// ```dart
/// getMoveNotation('rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1')
/// // Returns "1."
///
/// getMoveNotation('rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2')
/// // Returns "1..."
/// ```
String? getMoveNotation(String fen) {
  final moveInfo = getMoveInfo(fen);
  if (moveInfo == null) return null;

  final (fullMoveNumber, _, sideThatMoved) = moveInfo;
  return sideThatMoved == Side.white
      ? '$fullMoveNumber.' // White → "1."
      : '$fullMoveNumber...'; // Black → "1..."
}
// ── Private ───────────────────────────────────────────────────────────────

/// Parses a UCI string into a dartchess [Move].
/// Supports normal moves ("e2e4") and promotions ("e7e8q").
/// Returns null if the string is malformed.
NormalMove? parseUci(String uci) {
  if (uci.length < 4 || uci.length > 5) return null;
  try {
    final from = Square.fromName(uci.substring(0, 2));
    final to = Square.fromName(uci.substring(2, 4));
    Role? promotion;
    if (uci.length == 5) {
      promotion = _roleFromChar(uci[4]);
      if (promotion == null) return null;
    }
    return NormalMove(from: from, to: to, promotion: promotion);
  } catch (_) {
    return null;
  }
}

Role? _roleFromChar(String c) => switch (c.toLowerCase()) {
  'q' => Role.queen,
  'r' => Role.rook,
  'b' => Role.bishop,
  'n' => Role.knight,
  _ => null,
};

Square _castlingDest(Square kingFrom, Square rookSquare) {
  final kingside = rookSquare.file > kingFrom.file;
  return Square.fromCoords(File(kingside ? 6 : 2), kingFrom.rank);
}

/// Returns the SAN string for [move] played on [pos].
/// Falls back to UCI notation if SAN generation fails.
String sanFromMove(NormalMove move, Position pos) {
  try {
    final (_, san) = pos.makeSan(move);
    return san;
  } catch (_) {
    final promo = move.promotion?.letter ?? '';
    return '${move.from.name}${move.to.name}$promo';
  }
}

const String initialFen =
    'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

// ── ECO data  ─────────────────────────────────────

/// Super-group keys and display names, in presentation order.
List<(String, String)> ecoSuperGroups(AppLocalizations l10n) => [
  ('flank', l10n.ecoSuperGroupFlank),
  ('english', l10n.ecoSuperGroupEnglish),
  ('indian_flank', l10n.ecoSuperGroupIndianFlank),
  ('semi_open', l10n.ecoSuperGroupSemiOpen),
  ('open', l10n.ecoSuperGroupOpen),
  ('closed', l10n.ecoSuperGroupClosed),
];

/// Groups within each super-group: superGroupKey → [(groupCode, groupName)].
///
/// Values mirror the [_groupNames] map in eco_utils.dart but are structured
/// for presentation (grouped by super-group for the conditional chip row).
const Map<String, List<(String, String)>> ecoGroupsBySuperGroup = {
  'flank': [('A00', 'Irregular / Flank'), ('A04', 'Réti')],
  'english': [('A10', 'English')],
  'indian_flank': [
    ('A40', "Queen's Pawn Indian"),
    ('A51', 'Budapest Gambit'),
    ('A53', 'Old Indian / Benoni / Benko'),
    ('A80', 'Dutch'),
  ],
  'semi_open': [
    ('B00', 'Irregular Semi-open'),
    ('B01', 'Scandinavian'),
    ('B02', "Alekhine's"),
    ('B06', 'Pirc'),
    ('B10', 'Caro-Kann'),
    ('B20', 'Sicilian'),
    ('C00', 'French'),
  ],
  'open': [
    ('C20', 'Open Game'),
    ('C40', 'Open — Knights'),
    ('C50', 'Italian'),
    ('C60', 'Ruy López'),
  ],
  'closed': [
    ('D00', "Queen's Pawn Irregular"),
    ('D10', 'Slav'),
    ('D20', "QGA"),
    ('D30', "QGD"),
    ('D70', 'Neo-Grünfeld'),
    ('D80', 'Grünfeld'),
    ('E00', 'Catalan'),
    ('E10', 'Bogo-Indian'),
    ('E12', "Queen's Indian"),
    ('E20', 'Nimzo-Indian'),
    ('E60', "King's Indian"),
  ],
};

// ---------------------------------------------------------------------------
// PRIVATE UCI PARSING HELPERS
// ---------------------------------------------------------------------------

/// Parse UCI lines and returns a list of crude objects (Map)
List<Map<String, dynamic>> parseRawVariants(List<String> lines) {
  final Map<int, Map<String, dynamic>> best = {};

  for (final line in lines) {
    if (!line.startsWith('info')) continue;

    final mpv = intField(line, 'multipv') ?? 1;
    final cp = intField(line, 'cp') ?? 0;
    final mate = intField(line, 'mate');
    final pv = pvField(line);
    if (pv.isEmpty) continue;

    best[mpv] = {'rank': mpv, 'centipawns': cp, 'mateIn': mate, 'uciLine': pv};
  }

  // Sort by rank
  final result = best.values.toList();
  result.sort((a, b) => (a['rank'] as int).compareTo(b['rank'] as int));
  return result;
}

String? extractMoveFromBestmove(String line) {
  final match = RegExp(r'^bestmove\s+(\S+)').firstMatch(line);
  return match?.group(1);
}

/// Extracts an integer value for a given UCI key (e.g., "multipv 2" → 2).
int? intField(String line, String key) {
  final m = RegExp('$key (-?\\d+)').firstMatch(line);
  return m != null ? int.tryParse(m.group(1)!) : null;
}

/// Extracts the sequence of UCI moves following the " pv " token.
String pvField(String line) {
  final idx = line.indexOf(' pv ');
  return idx == -1 ? '' : line.substring(idx + 4).trim();
}

/// Flips the active color in a FEN string and clears the en passant square.
/// Other fields (piece placement, castling rights, halfMove clock, fullMove number)
/// remain unchanged.
///
/// Example:
///   "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1"
///   -> "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 1"
String flipTurnInFen(String fen) {
  final parts = fen.split(' ');
  if (parts.length < 2) {
    throw ArgumentError(
      'Invalid FEN: expected at least 2 fields separated by spaces',
    );
  }

  // Toggle active color
  final activeColor = parts[1];
  if (activeColor != 'w' && activeColor != 'b') {
    throw ArgumentError(
      'Invalid active color field: expected "w" or "b", got "$activeColor"',
    );
  }
  parts[1] = activeColor == 'w' ? 'b' : 'w';

  // Clear en passant target square
  if (parts.length >= 4) {
    parts[3] = '-';
  }

  return parts.join(' ');
}

// ── Move conversion ──────────────────────────────────────────────────────

/// Converts a [NormalMove] to its UCI string representation.
///
/// UCI format: `<from><to>[promotion]` where promotion is the lowercase
/// piece letter ('q', 'r', 'b', 'n') or absent for non-promotion moves.
///
/// Examples: `"e2e4"`, `"e7e8q"`.
String moveToUci(NormalMove move) =>
    '${move.from.name}${move.to.name}${move.promotion?.letter ?? ''}';

// ── History entry construction ───────────────────────────────────────────

/// Builds a [GameMove] history entry for a move played at [fen].
///
/// SAN notation is derived via [uciToSan] so the move navigator can display
/// moves in standard algebraic form.  If SAN conversion fails (malformed
/// input), the raw UCI string is used as a fallback.
///
/// The [gameId] is set to the sentinel `'__habit_trainer__'`; callers that
/// use this helper outside the habit trainer should supply their own value.
GameMove buildGameMove({
  required String uci,
  required String fen,

  String gameId = '__habit_trainer__',
}) {
  final san = uciToSan(fen, uci) ?? uci;
  final position = Chess.fromSetup(Setup.parseFen(fen));
  final moveNumber = position.fullmoves;
  final halfMove = position.turn == Side.white ? 0 : 1;
  return GameMove(
    gameId: gameId,
    moveNumber: moveNumber,
    halfMove: halfMove,
    san: san,
    uci: uci,
  );
}

// ── History replay ───────────────────────────────────────────────────────

/// Reconstructs the FEN at a given history [index] by replaying moves from
/// [initialFen].
///
/// Returns [initialFen] when [index] is -1 (the position before any moves).
/// If a move in [history] cannot be parsed as SAN from the current position
/// (e.g. corrupted history), replay stops at that point and the partial FEN
/// is returned.
///
/// Used by the notifier's [goTo] method and by [_fenAtIndex] inside the
/// habit trainer.
String fenAtIndex({
  required int index,
  required String initialFen,
  required List<GameMove> history,
}) {
  if (index < 0) return initialFen;

  var pos = Chess.fromSetup(Setup.parseFen(initialFen));
  for (var i = 0; i <= index && i < history.length; i++) {
    final mv = pos.parseSan(history[i].san);
    if (mv == null) break;
    pos = pos.play(mv) as Chess;
  }
  return pos.fen;
}

// ── Board orientation default ────────────────────────────────────────────

/// Default board orientation used when no player side has been chosen yet.
///
/// The habit trainer shows the board from White's perspective in the side
/// picker and loading phases.  Widgets that need a non-nullable orientation
/// before [HabitTrainerState.playerSide] is set use this constant.
const Side defaultOrientation = Side.white;

/// Utility  for the centipawns of the move in the rank-1 of [variants], always from the side to move perspective
/// Mate scores are converted to a large sentinel value (±100 000 cp) to keep
/// them comparable with centipawn losses in downstream arithmetic.
int compCentipawns(int? mateIn, int cp) {
  if (mateIn != null) {
    return mateIn > 0 ? 100000 : -100000;
  }
  return cp;
}

///Determine if a move is a promotion, so we can inform ChessGroundBoard to let the user choose the promoted piece
bool isPromotionMove(Position pos, NormalMove move) {
  final piece = pos.board.pieceAt(move.from);
  final isPromotion =
      piece?.role == Role.pawn &&
      ((pos.turn == Side.white && move.to.rank == Rank.eighth) ||
          (pos.turn == Side.black && move.to.rank == Rank.first));
  return isPromotion;
}

bool isPromotionMoveFromFen(String fen, NormalMove move) {
  return isPromotionMove(Chess.fromSetup(Setup.parseFen(fen)), move);
}

/// Formats a Stockfish centipawn evaluation or mate score as a human-readable
/// string, always expressed from the perspective of the side that moved.
///
/// ## Centipawn values
///
/// [cp] is stored from White's perspective (positive = White is better).
/// [isWhiteMove] is used to flip the sign when the move was made by Black,
/// so the returned string always reflects how good or bad the position was
/// **for the player who just moved**:
///
/// - `+1.2`  → the position is 1.2 pawns in favour of the moving side.
/// - `−0.8`  → the position is 0.8 pawns against the moving side.
/// - `0.0`   → equal position.
///
/// ## Mate scores
///
/// When [mate] is non-null, the centipawn value is ignored and a mate
/// indicator is returned instead:
///
/// - `#3`  → the moving side has mate in 3.
/// - `#−2` → the moving side is being mated in 2.
///
/// The mate value follows the same White-perspective convention as [cp]:
/// positive = White is mating. The sign is flipped for Black moves so the
/// result is always from the moving side's perspective.
///
/// ## Null safety
///
/// Returns `—` when both [cp] and [mate] are null (no Stockfish data).
String formatEvalForSide({
  required int? cp,
  required int? mate,
  required bool isWhiteMove,
}) {
  if (mate != null) {
    // Flip sign for Black so the value is from the moving side's perspective.
    final sideRelativeMate = isWhiteMove ? mate : -mate;
    return '#$sideRelativeMate';
  }

  if (cp == null) return '—';

  // Flip sign for Black moves: a positive White-perspective value means
  // Black's position is worse, so from Black's perspective it is negative.
  final sideRelativeCp = isWhiteMove ? cp : -cp;
  final pawns = sideRelativeCp / 100.0;
  final sign = pawns >= 0 ? '+' : ''; // '-' is implicit for negative doubles
  return '$sign${pawns.toStringAsFixed(1)}';
}

/// Formats a raw centipawn loss as a pawn-unit string for display.
///
/// [cpLoss] is always a non-negative integer (see [GameMove.evalLoss]).
/// Returns `—` when null, `0.0` when zero, or e.g. `2.0` for 200 cp.
///
/// A loss is inherently unsigned (it represents magnitude of the drop),
/// so no `+` / `−` prefix is added.
String formatCpLoss(int? cpLoss) {
  if (cpLoss == null) return '—';
  return (cpLoss / 100.0).toStringAsFixed(1);
}

/// Material values in centipawns (standard).
const Map<Role, int> _pieceValues = {
  Role.pawn: 100,
  Role.knight: 300,
  Role.bishop: 300,
  Role.rook: 500,
  Role.queen: 900,
  Role.king: 0, // king excluded from exchangeable material
};

//@visibleForTesting
Map<Role, int> get pieceValues => _pieceValues;

/// Evaluates the material balance from a FEN string.
///
/// Returns the material balance from the white perspective, in centipawns
/// Example: (white: 4000, black: 3900) -> +100
int evaluateMaterialFromFEN(String fen) {
  // Parse FEN using Setup.parseFen and create a Chess position.
  final setup = Setup.parseFen(fen);
  final chess = Chess.fromSetup(setup);

  int white = 0;
  int black = 0;

  // Iterate over all pieces on the board.
  for (final entry in chess.board.pieces) {
    final piece = entry.$2; // The Piece object.
    final value = _pieceValues[piece.role] ?? 0;
    if (piece.color == Side.white) {
      white += value;
    } else {
      black += value;
    }
  }

  return white - black;
}

/// Converts a [GameMove] into a dartchess [NormalMove] using its UCI
/// notation, without needing to replay or hold a board position.
///
/// Returns `null` if [GameMove.uci] is absent (e.g. moves imported before
/// the `uci` field existed) or if the UCI string fails to parse. For those
/// legacy rows, fall back to `position.parseSan(move.san)`, which does
/// require the position before the move.
NormalMove? moveFromGameMove(GameMove move) {
  final uci = move.uci;
  if (uci == null) return null;
  try {
    return NormalMove.fromUci(uci);
  } catch (_) {
    // Malformed UCI string (corrupt data) — treat as unavailable.
    return null;
  }
}

/// Net material balance of a position, broken down by piece type so the UI
/// can show e.g. "+4 (+R +N -B)" instead of a bare number.
///
/// [perRole] only contains roles where the two sides' counts differ; a role
/// both sides have in equal number is omitted, since it cancels out and
/// carries no information.
class MaterialDiff {
  const MaterialDiff({required this.total, required this.perRole});

  /// Point difference, positive favors white.
  final int total;

  /// Net count per role that isn't tied, positive favors white.
  final Map<Role, int> perRole;

  /// This diff from [side]'s point of view: positive means [side] is ahead.
  int totalFor(Side side) => side == Side.white ? total : -total;

  /// [perRole] from [side]'s point of view.
  Map<Role, int> perRoleFor(Side side) {
    if (side == Side.white) return perRole;
    return perRole.map((role, net) => MapEntry(role, -net));
  }
}

/// Computes [MaterialDiff] directly from the board's current pieces, by
/// counting each role per side — works for any position, including one
/// entered from an arbitrary FEN, since it never depends on capture history.
MaterialDiff materialDiffOf(Position pos) {
  final board = pos.board;
  var total = 0;
  final perRole = <Role, int>{};

  for (final entry in pieceValues.entries) {
    final role = entry.key;
    final value = entry.value;
    final white = board.byRole(role).intersect(board.bySide(Side.white)).size;
    final black = board.byRole(role).intersect(board.bySide(Side.black)).size;
    final net = white - black;
    if (net != 0) {
      perRole[role] = net;
      total += net * value;
    }
  }
  return MaterialDiff(total: total, perRole: perRole);
}
