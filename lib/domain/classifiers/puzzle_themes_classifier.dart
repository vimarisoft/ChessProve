import 'package:chess_line_tagger/chess_line_tagger.dart' as tagger;
import 'package:flutter/widgets.dart';
import 'package:chess_prove/domain/classifiers/line_builders.dart';
import 'package:chess_prove/domain/entities/game_move.dart';

import '../entities/move_tag.dart';
import 'move_context.dart';

/// Maximum number of plies after the blunder that we hand to [tagger.tagLine].
/// It matches the 12-ply horizon of Lichess variations; `mateIn5` needs 9
/// plies from the POV. Exposed so the caller can truncate `followingMoves`.
const int kMaxFollowingPlies = 12;

/// Every [tagger.PuzzleTheme] mapped to its [MoveTag]. The map covers the
/// full theme catalogue so pruning only requires deleting rows; the actual
/// emission is decided by [MoveTagKind.isEmitted].
const Map<String, MoveTag> _themeToTag = {
  // ── tactical: motifs ──
  'advancedPawn': MoveTag.tacticalAdvancedPawn,
  'attackingF2F7': MoveTag.tacticalAttackingF2F7,
  'capturingDefender': MoveTag.tacticalCapturingDefender,
  'discoveredAttack': MoveTag.tacticalDiscoveredAttack,
  'doubleCheck': MoveTag.tacticalDoubleCheck,
  'exposedKing': MoveTag.tacticalExposedKing,
  'fork': MoveTag.tacticalFork,
  'hangingPiece': MoveTag.tacticalHangingPiece,
  'kingsideAttack': MoveTag.tacticalKingsideAttack,
  'pin': MoveTag.tacticalPin,
  'queensideAttack': MoveTag.tacticalQueensideAttack,
  'sacrifice': MoveTag.tacticalSacrifice,
  'skewer': MoveTag.tacticalSkewer,
  'trappedPiece': MoveTag.tacticalTrappedPiece,
  // ── tactical: advanced ──
  'attraction': MoveTag.tacticalAttraction,
  'clearance': MoveTag.tacticalClearance,
  'collinearMove': MoveTag.tacticalCollinearMove,
  'defensiveMove': MoveTag.tacticalDefensiveMove,
  'deflection': MoveTag.tacticalDeflection,
  'interference': MoveTag.tacticalInterference,
  'intermezzo': MoveTag.tacticalIntermezzo,
  'quietMove': MoveTag.tacticalQuietMove,
  'xRayAttack': MoveTag.tacticalXRayAttack,
  // ── tactical: mates ──
  'mate': MoveTag.tacticalMate,
  'mateIn1': MoveTag.tacticalMateIn1,
  'mateIn2': MoveTag.tacticalMateIn2,
  'mateIn3': MoveTag.tacticalMateIn3,
  'mateIn4': MoveTag.tacticalMateIn4,
  'mateIn5': MoveTag.tacticalMateIn5,
  // ── tactical: mateThemes ──
  'anastasiaMate': MoveTag.tacticalAnastasiaMate,
  'arabianMate': MoveTag.tacticalArabianMate,
  'backRankMate': MoveTag.tacticalBackRankMate,
  'bodenMate': MoveTag.tacticalBodenMate,
  'doubleBishopMate': MoveTag.tacticalDoubleBishopMate,
  'dovetailMate': MoveTag.tacticalDovetailMate,
  'hookMate': MoveTag.tacticalHookMate,
  'smotheredMate': MoveTag.tacticalSmotheredMate,
  // ── tactical: specialMoves ──
  'castling': MoveTag.tacticalCastling,
  'enPassant': MoveTag.tacticalEnPassant,
  'promotion': MoveTag.tacticalPromotion,
  'underPromotion': MoveTag.tacticalUnderPromotion,
  // ── tactical: not emitted (mapped for completeness; filtered out) ──
  'zugzwang': MoveTag.tacticalZugzwang,
  'advantage': MoveTag.tacticalAdvantage,
  'crushing': MoveTag.tacticalCrushing,
  'equality': MoveTag.tacticalEquality,
  'long': MoveTag.tacticalLong,
  'oneMove': MoveTag.tacticalOneMove,
  'short': MoveTag.tacticalShort,
  'veryLong': MoveTag.tacticalVeryLong,
  // ── endgameType (all from ThemeGroup.phases) ──
  'bishopEndgame': MoveTag.endgameBishop,
  'knightEndgame': MoveTag.endgameKnight,
  'pawnEndgame': MoveTag.endgamePawn,
  'queenEndgame': MoveTag.endgameQueen,
  'queenRookEndgame': MoveTag.endgameQueenRook,
  'rookEndgame': MoveTag.endgameRook,
};

/// Emits one [MoveTag] per detected Lichess puzzle theme on the tactical
/// line that justifies the blunder in [ctx]. Returns an empty set when the
/// line cannot be built or contains no relevant theme.
///
/// [origin] is passed in (already computed by the caller) to avoid running
/// [classifyOrigin] twice: it decides which line to reconstruct.
Set<MoveTag> classifyPuzzleThemes(MoveContext ctx, {required MoveTag origin}) {
  // Fallback used when no line can be built. Every analyzed blunder gets at
  // least one tag per multi-valued category, mirroring `originUnclassified`.
  const unclassified = {
    MoveTag.tacticalUnclassified,
    MoveTag.endgameUnclassified,
  };
  final line = switch (origin) {
    // Own blunder: replay the opponent's real continuation. If the opponent
    // did not punish, `tagLine` yields no themes and we return an empty set.
    MoveTag.originOwn => _lineFromFollowing(ctx),
    // Missed opportunity: the opponent's error at N-1, then the engine's
    // refutation (`best` + `variation`): how the error could have been
    // punished, which is what we want.
    MoveTag.originOpponentErrorMissed => buildVariationLine(ctx),
    // Unclassified origin: no reliable line to build.
    _ => null,
  };
  if (line == null) {
    debugPrint(
      '[tagger] NO LINE origin=$origin '
      '| move.uci=${ctx.move.uci} '
      '| fenBefore=${ctx.move.fenBefore} '
      '| best=${ctx.move.best} '
      '| variation=${ctx.move.variation} '
      '| prev.uci=${ctx.previousMove?.uci} '
      '| prev.fenBefore=${ctx.previousMove?.fenBefore} '
      '| followingLen=${ctx.followingMoves.length} '
      '| followingUcis=${ctx.followingMoves.map((m) => m.uci).toList()}',
    );
    return unclassified;
  }
  debugPrint('[tagger] LINE fen=${line.fen} moves=${line.moves}');
  try {
    final result = tagger.tagLine(
      tagger.TacticalLine.san(line.fen, line.moves),
    );
    debugPrint(
      '[tagger] themes=${result.themes.keys.map((t) => t.name).toList()} '
      'error=${result.error}',
    );
    final tags = <MoveTag>{};
    for (final theme in result.themes.keys) {
      if (_themeToTag[theme.name] case final tag? when tag.isEmitted) {
        tags.add(tag);
      }
    }
    // Fill in the "unclassified" fallback per category when nothing fired.
    if (!tags.any((t) => t.category == MoveTagCategory.tacticalTheme)) {
      tags.add(MoveTag.tacticalUnclassified);
    }
    if (!tags.any((t) => t.category == MoveTagCategory.endgameType)) {
      tags.add(MoveTag.endgameUnclassified);
    }
    return tags;
  } on FormatException catch (e) {
    debugPrint('[tagger] FormatException: $e');
    // Invalid FEN or an unplayable move in the line: never throw from a
    // classifier. Return no puzzle tags instead.
    return unclassified;
  }
}

// --- Line builders ----------------------------------------------------------

/// Case A — own blunder: FEN before the blunder, then the real continuation
/// up to (excluding) the next blunder by either side. Later themes belong to
/// that blunder. If the opponent did not punish, the tagger finds no themes.
ClassifierLine? _lineFromFollowing(MoveContext ctx) {
  final fen = ctx.move.fenBefore;
  final san = ctx.move.san;
  if (fen == null || san.isEmpty) return null;
  // Stop at the first empty SAN or blunder. Skipping a gap would misalign
  // the tagger (strictly alternating plies).
  final moves = [san];
  for (final m in ctx.followingMoves) {
    if (m.san.isEmpty || _isBlunder(m)) break;
    moves.add(m.san);
  }
  return buildLine(fen, moves);
}

bool _isBlunder(GameMove move) => move.judgmentName == 'Blunder';
