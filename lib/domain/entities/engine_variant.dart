import 'package:dartchess/dartchess.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;

class EngineVariant {
  /// The position just analyzed
  final String fen;
  final int rank;
  final int centipawns;
  final int? mateIn;
  final String uciLine;
  final String sanLine;
  String get uciMove => uciLine.split(' ').first;
  String get sanMove => sanLine.split(' ').first;
  int get compCentipawns => chess_utils.compCentipawns(mateIn, centipawns);
  Side get sideToMove => Chess.fromSetup(Setup.parseFen(fen)).turn;
  // Utility getter for the centipawns of the move in the rank-1 of [variants],  from the side parameter  perspective

  int sideCentipawns(Side side) =>
      side == sideToMove ? centipawns : -centipawns;
  int get whiteCentipawns => sideCentipawns(Side.white);
  int? get whiteMateIn =>
      mateIn == null ? null : (sideToMove == Side.white ? mateIn! : -mateIn!);

  const EngineVariant({
    required this.fen,
    required this.rank,
    required this.centipawns,
    this.mateIn,
    required this.uciLine,
    required this.sanLine,
  });
}

class AnalysisFinalResult {
  /// The position just analyzed
  final String fen;

  /// The top-N engine variants for the opponent, sorted best-first.
  final List<EngineVariant> variants;

  ///The best move, usually rank-1 of [variants], but some engines like Lc0 with high temperature can choose another, even not included in variants.
  final EngineVariant bestMove;

  /// Utility getter for the centipawns of the move in the rank-1 of [variants], always from the side to move perspective
  /// Mate scores are converted to a large sentinel value (±100 000 cp) to keep
  /// them comparable with centipawn losses in downstream arithmetic.
  int get posCentipawns => chess_utils.compCentipawns(
    variants.first.mateIn,
    variants.first.centipawns,
  );

  // Utility getter for the centipawns of the move in the rank-1 of [variants],  from the side parameter  perspective

  int sideCentipawns(Side side) =>
      side == sideToMove ? posCentipawns : -posCentipawns;

  /// The UCI string of the engine's move in the rank-1 of [variants].
  String get topUci => variants.first.uciMove;

  Side get sideToMove => Chess.fromSetup(Setup.parseFen(fen)).turn;
  const AnalysisFinalResult({
    required this.fen,
    required this.variants,
    required this.bestMove,
  });
}
