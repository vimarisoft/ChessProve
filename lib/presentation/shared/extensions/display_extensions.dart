import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/core/utils/format_utils.dart';
import 'package:chess_prove/domain/entities/game.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

extension GameDisplayExtension on Game {
  String get formattedDate =>
      DateTime.fromMillisecondsSinceEpoch(createdAt).toLocalDate();
}

extension GameMoveDisplayExtension on GameMove {
  String get evalBeforePawns => evalBefore.toCentipawnDisplay();
  String get evalBefore2Pawns => evalBefore2.toCentipawnDisplay();
  String get evalAfterPawns => evalAfter.toCentipawnDisplay();
  String get mateAfterString => mateAfter.toMateDisplay();
  String get mateBeforeString => mateBefore.toMateDisplay();
  String get evalOrMateAfterString =>
      mateAfter != null ? mateAfterString : evalAfterPawns;

  String get evalOrMateBeforeString =>
      mateBefore != null ? mateBeforeString : evalBeforePawns;

  /// Signed centipawn loss for this move, formatted as pawns (e.g. "−4.12 ♟").
  ///
  /// Uses [GameMove.evalLoss] as the source of truth for the magnitude, but
  /// never shows the raw [kMatePenaltyCp] sentinel used internally for
  /// sorting — a move that transitions into or out of forced mate shows a
  /// textual fallback instead, since a centipawn number would be misleading.
  /// Distinguishes the two mate transitions that a blunder can cause:
  /// - The mover now walks into a forced mate against themselves → "mate".
  /// - The mover had a forced mate available and let it slip → "mate perdido".
  /// Returns "—" when there is no evaluation data at all.
  String lossLabel(AppLocalizations l10n) {
    if (mateAfter != null || mateBefore != null) return _mateLossLabel(l10n);
    if (evalBefore == null || evalAfter == null) return '—';
    return '−${(evalLoss / 100).toStringAsFixed(2)} ♟';
  }

  /// Picks between the two mate-related loss labels based on whose forced
  /// mate [mateBefore]/[mateAfter] represent, relative to the side that
  /// made this move ([isWhiteMove]).
  String _mateLossLabel(AppLocalizations l10n) {
    // The opponent now has a forced mate against the mover.
    final opponentMatesAfter =
        mateAfter != null && (isWhiteMove ? mateAfter! < 0 : mateAfter! > 0);
    if (opponentMatesAfter) return l10n.lossMate;

    // The mover had a forced mate available before this move.
    final moverHadMateBefore =
        mateBefore != null && (isWhiteMove ? mateBefore! > 0 : mateBefore! < 0);
    if (moverHadMateBefore) return l10n.lossMateMissed;

    // Rare edge case (e.g. mate persists on both sides of the move) —
    // Lichess only flags genuine blunders, so this should be uncommon.
    return l10n.lossMate;
  }

  /// Builds the "before ➜ after" evaluation chain string used to explain a
  /// [lossLabel] figure. When [includeBefore2] is true (missed opportunities)
  /// prepends [evalBefore2Pawns] — the evaluation before the opponent handed
  /// over the advantage. Uses [DisplayStrings.arrowRightThick] as separator
  /// so every screen shows the same arrow style.
  String evalChainLabel({required bool includeBefore2}) {
    final values = [
      if (includeBefore2) evalBefore2Pawns,
      evalOrMateBeforeString,
      evalOrMateAfterString,
    ];
    return values.join(' ${DisplayStrings.arrowRightThick} ');
  }

  /// Remaining clock time after this move, formatted as "m:ss".
  ///
  /// Null when [clockCentis] was not recorded (e.g. correspondence games or
  /// legacy imports). Named distinctly from [GameFormatting.clockLabel]
  /// (which describes the game's time control, e.g. "5+3") to avoid confusion.
  String? get clockAfterLabel {
    final centis = clockCentis;
    if (centis == null) return null;
    final totalSeconds = centis ~/ 100;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  /// Move label for list tile titles, followed by its annotation symbol.
  String get moveLabel => '$moveLabelNoAnnotations$annotationSymbol ';

  /// Move label without the annotation symbol (e.g. "12… Nf3").
  String get moveLabelNoAnnotations {
    return isWhiteMove ? '$moveNumber. $san' : '$moveNumber… $san';
  }

  /// Standard annotation symbol for the move's judgment (e.g. ??, ?, ?!, !).
  String get annotationSymbol {
    final category = JudgmentCategory.fromString(judgmentName);

    switch (category) {
      case JudgmentCategory.blunder:
        return '??';
      case JudgmentCategory.mistake:
        return '?';
      case JudgmentCategory.inaccuracy:
        return '?!';
      case JudgmentCategory.good:
        return '!';
      case JudgmentCategory.excellent:
        return '!!';
      case JudgmentCategory.best:
        return '!!';
      case JudgmentCategory.other:
        return '';
    }
  }
}
// ── GameMove → chessground annotation ───────────────────────────────────────

/// Chessboard square-highlight color per annotation symbol, following the
/// conventional severity scale used in chess literature (blunder → red,
/// mistake → orange, good move → green, brilliant → blue). Adjust freely if
/// you want a different palette.
const Map<String, Color> _annotationColors = {
  '??': Colors.red,
  '?': Colors.deepOrange,
  '?!': Colors.orange,
  '!?': Colors.lightGreen,
  '!': Colors.green,
  '!!': Colors.blue,
};

extension GameMoveChessgroundAnnotation on GameMove {
  /// Builds the chessground `annotations` map entry for this move (0 or 1
  /// entries), keyed by the move's destination square — read directly from
  /// [uci], with no need to replay the game to know where the piece landed.
  ///
  /// Returns an empty map when there is no annotation symbol ([annotationSymbol]
  /// is `''`) or no [uci] to resolve a square from (e.g. legacy rows).
  Map<Square, Annotation> get chessgroundAnnotation {
    final symbol = annotationSymbol;
    final moveUci = uci;
    if (symbol.isEmpty || moveUci == null) return {};

    final move = NormalMove.fromUci(moveUci);
    return {
      move.to: Annotation(
        symbol: symbol,
        color: _annotationColors[symbol] ?? Colors.grey,
      ),
    };
  }
}

extension ChessExtensionDouble on double? {
  /// Formats a win-rate fraction (0.0–1.0) as a percentage string.
  ///
  /// The [decimals] parameter controls precision (default 0 for compact display,
  /// use 1 for the detail screen's slightly wider layout).
  ///
  /// Examples:
  /// ```dart
  /// formatWinRate(0.625)          // "63%"
  /// 0.625.formatPercent()            // "63%"
  /// 0.625.formatPercent(decimals: 1) // "62.5%"
  /// ```
  String formatPercent({int decimals = 0}) {
    if (this == null) return '';
    return '${(this! * 100).toStringAsFixed(decimals)}%';
  }
}

extension ChessExtensionInt on int? {
  /// Converts centipawns to pawns with two decimals, or '' when null.
  String get asPawnsStringOrEmpty {
    if (this == null) return '';
    return (this! / 100).toStringAsFixed(2);
  }

  /// Formats a raw game count into a compact, human-readable string.
  ///
  /// Thresholds:
  /// - ≥ 1 000 000 → "1.5M"  (one decimal place)
  /// - ≥ 1 000     → "25k"   (no decimal place)
  /// - < 1 000     → "800"   (exact)
  ///
  /// Examples:
  /// ```dart
  /// 1_500_000.formatMk // "1.5M"
  /// 25_000.formatMk    // "25k"
  /// 800.formatMk       // "800"
  /// 0.formatMk         // "0"
  /// ```
  String get formatMk {
    if (this == null) return '';

    if (this! >= 1_000_000) return '${(this! / 1_000_000).toStringAsFixed(1)}M';
    if (this! >= 1_000) return '${(this! / 1_000).toStringAsFixed(0)}k';
    return '$this';
  }
}

extension OpeningStatsMoveInfo on OpeningMoveStat {
  String moveInfoMessage(AppLocalizations l10n) => l10n.openingMoveInfo(
    moveSan,
    totalGames.formatMk,
    globalTotalGames.formatMk,
    (playedRate * 100).round(),
    (playerWinningRate * 100).round(),
    (playerWinningRateBefore * 100).round(),
    (playerWinningRate * 100 - playerWinningRateBefore * 100).round(),
  );
}

class DisplayStrings {
  static const String whiteDisk = '⚪';
  static const String blackDisk = '⚫';
  static String whiteSide(AppLocalizations l10n) =>
      '$whiteDisk ${l10n.sideWhite}';
  static String blackSide(AppLocalizations l10n) =>
      '$blackDisk ${l10n.sideBlack}';

  // Arrows
  static const String arrowRightThick = '➜'; // U+279C
  static const String arrowRightShaded = '➝'; // U+279D
  static const String arrowRightFilled = '➞'; // U+279E
  static const String arrowUpThick = '⬆'; // U+2B06
  static const String triangleUpThick = '▲';
  // Stars
  static const String starWhite = '☆'; // U+2606
  static const String starBlack = '★'; // U+2605
  static const String star = '⭐'; // U+2B50
  static const String starShining = '🌟'; // U+1F31F

  // Hearts
  static const String heartBlack = '🖤'; // U+1F5A4
  static const String heartWhite = '🤍'; // U+1F90D
  static const String heartYellow = '💛'; // U+1F49B

  static const String celebration = '🎉';
  static const String happyFace = '😊';

  static const String evalBalance = '⚖'; // U+2696
  static const String clock = '⏱'; // U+23F1
}

extension GameFormatting on Game {
  /// "5+3" clock label, or `null` when there is no clock (e.g. correspondence).
  String? get clockLabel {
    final c = clock;
    if (c == null) return null;
    return '${c.initial ~/ 60}+${c.increment}';
  }

  /// Time-control label, e.g. "Blitz 5+3" or "Correspondence".
  String get speedLabel {
    final capitalized = speed.isEmpty
        ? speed
        : '${speed[0].toUpperCase()}${speed.substring(1)}';
    final clock = clockLabel;
    return clock == null ? capitalized : '$capitalized $clock';
  }

  /// "52.3% / 48.1%" accuracy summary, or `null` when either side lacks
  /// post-game analysis.
  String? get accuracyLabel {
    final white = players.white.analysis?.accuracy;
    final black = players.black.analysis?.accuracy;
    if (white == null || black == null) return null;
    return '${white.toStringAsFixed(1)}% / ${black.toStringAsFixed(1)}%';
  }
}
