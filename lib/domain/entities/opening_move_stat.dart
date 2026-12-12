import 'package:dartchess/dartchess.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;

part 'opening_move_stat.freezed.dart';
part 'opening_move_stat.g.dart';

/// A row = one possible move from a specific position,
/// with the global stats of that position and the stats of that move,
/// all under certain filters.
///
/// Uniqueness key: (fen, moveUci, filterVariant, filterSpeed, filterRatings, filterSince)
@freezed
abstract class OpeningMoveStat with _$OpeningMoveStat {
  const OpeningMoveStat._();

  const factory OpeningMoveStat({
    // ── Position ──────────────────────────────────────────────────────────────
    required String fen,

    // ── Global position stats ─────────────────────────────────────────────────
    required int globalWhite,
    required int globalDraws,
    required int globalBlack,
    String? globalEco, // e.g. "B20"
    String? globalName, // e.g. "Sicilian Defense"
    // ── Specific move ───────────────────────────────────────────────────────
    required String moveUci, // e.g. "e2e4"
    required String moveSan, // e.g. "e4"
    required int averageRating,
    required int white,
    required int draws,
    required int black,
    String? eco, // ECO of the opening resulting after this move
    String? name, // Name of the opening resulting after this move
    // ── Retrieval metadata ─────────────────────────────────────────────
    required DateTime dateRetrieved,

    // ── Applied filters ─────────────────────────────────────────────────────
    @Default('standard') String filterVariant,
    required String filterSpeed, // null = all
    required String filterRatings, // null = all; e.g. ["1600","1800"]
    required String filterSince, // null = no limit; format 'YYYY-MM'
  }) = _OpeningMoveStat;

  factory OpeningMoveStat.fromJson(Map<String, dynamic> json) =>
      _$OpeningMoveStatFromJson(json);

  // ── Computed getters ────────────────────────────────────────────────────
  int get totalGames => white + draws + black;
  int get globalTotalGames => globalWhite + globalDraws + globalBlack;
  Side get sideThatMoved =>
      (chess_utils.getMoveInfo(fen)?.$3 ?? Side.black) == Side.black
      ? Side.white
      : Side.black;
  double get playerWinningRate =>
      sideThatMoved == Side.white ? whiteWinRate : blackWinRate;
  double get playerWinningRateBefore =>
      sideThatMoved == Side.white ? whiteWinRateBefore : blackWinRateBefore;
  double get playedRate =>
      globalTotalGames == 0 ? 0 : totalGames / globalTotalGames;
  double get whiteWinRate => totalGames == 0 ? 0 : white / totalGames;
  double get blackWinRate => totalGames == 0 ? 0 : black / totalGames;
  double get whiteWinRateBefore =>
      totalGames == 0 ? 0 : globalWhite / globalTotalGames;
  double get blackWinRateBefore =>
      totalGames == 0 ? 0 : globalBlack / globalTotalGames;
  double winRateFor({required bool isWhiteTurn}) =>
      isWhiteTurn ? whiteWinRate : blackWinRate;
}
