import 'package:chess_prove/domain/entities/opening_move_stat.dart';

extension OpeningMoveStatListExtension on List<OpeningMoveStat> {
  /// Returns every move whose winRate falls within [tolerance] below the
  /// **best** available winRate.
  ///
  /// [tolerance] is a fraction in `0..1` (i.e. `0.02` = 2 %).
  /// Example: best = 0.50, tolerance = 0.02 → returns every move with
  /// winRate >= 0.48 (the best one included).
  ///
  /// Result is sorted by winR by totalGames descending
  /// as a tie-breaker.
  List<OpeningMoveStat> bestMovesFor(
    bool isWhiteTurn, {
    double tolerance = 0,
    int minFrequency = 1,
  }) {
    final candidates = where((s) => s.totalGames >= minFrequency).toList();
    if (candidates.isEmpty) return const [];

    double winRate(OpeningMoveStat s) => s.winRateFor(isWhiteTurn: isWhiteTurn);

    final bestWin = candidates.map(winRate).reduce((a, b) => a > b ? a : b);
    final threshold = bestWin - tolerance;

    return candidates.where((s) => winRate(s) >= threshold).toList()
      ..sort((a, b) {
        final cmp = winRate(b).compareTo(winRate(a)); // desc
        return cmp != 0 ? cmp : b.totalGames.compareTo(a.totalGames);
      });
  }

  /// The UCI of the best move, or `null` if there are no candidates.
  /// Delegates to [bestMovesFor] with `tolerance: 0`, so it keeps the
  /// `totalGames` tie-breaker (same behavior as before).
  String? bestMoveUciFor(bool isWhiteTurn, {int minFrequency = 1}) {
    final best = bestMovesFor(isWhiteTurn, minFrequency: minFrequency);
    return best.isEmpty ? null : best.first.moveUci;
  }
}
