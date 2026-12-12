// presentation/shared/widgets/opening_arrow_shapes.dart

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_constants.dart';

/// Builds the set of [Arrow] shapes that visualize Lichess opening-explorer
/// statistics on a [ChessBoardWidget].
///
/// ## Design
///
/// This is a **pure function** — it has no state and no side-effects.  It
/// takes raw data, applies a consistent visual mapping, and returns an
/// immutable set of [Shape] objects ready to pass to [ChessBoardWidget.shapes].
///
/// - Both width (`scale`) and opacity are proportional to win%, so the
///   strongest move is visually dominant in two independent visual channels.
/// - Normalization uses the **min–max range** of the candidate set, which
///   amplifies visual differences even when win percentages are numerically
///   close.
/// - The played move, if exists, is always included in the candidate set, even if it falls
///   outside the top-N by win%.
/// - Move identity is always compared by **UCI string** (`moveUci`), not by
///   SAN notation — SAN can be ambiguous across positions when the same piece
///   can move to the same square from two origins.
///
/// ## Arrow color semantics
///
/// | color | Meaning |
/// |--------|---------|
/// | Blue   | The move the user actually played |
/// | Green  | Moves whose win% is ≥ the played move's win% |
/// | Grey   | Moves whose win% is < the played move's win% |
///
/// When [playedUci] is null (e.g. pure exploration / browsing mode) every
/// arrow is rendered green, since there is no reference move to compare
/// against.
///
/// ## Parameters
///
/// - [stats]          List of [OpeningMoveStat] from the Lichess opening DB.
/// - [isWhiteTurn]    Whether to read white's or black's win rate for each
///                    move.  Pass `position.turn == Side.white`.
/// - [playedUci]      UCI string of the move the user played (e.g. `"e2e4"`).
///                    Pass `null` when no specific move was played (browsing).
/// - [maxCandidates]  Maximum number of arrows to draw (default 5).  The
///                    played move is always included on top of this limit.
/// - [minFrequency]   Minimum total games (`white + draws + black`) a move
///                    must have to be considered as a candidate arrow.
///                    Moves below this threshold are ignored **unless** they
///                    are the played move (which is always shown).  Defaults
///                    to `5`.
///
/// ## Usage
///
/// ```dart
/// ChessBoardWidget(
///   fen: state.fen,
///   shapes: buildOpeningArrowShapes(
///     stats: state.stats,
///     isWhiteTurn: state.playerSide == Side.white,
///     playedUci: state.playedUci,
///     minFrequency: 5,  // only show moves with at least 5 total games
///   ),
/// )
/// ```
ISet<Shape> buildOpeningArrowShapes({
  required List<OpeningMoveStat> stats,
  required bool isWhiteTurn,
  String? playedUci,
  int maxCandidates = maxOpeningArrows,
  int minFrequency = minFreqInOpeningStats,
}) {
  // Nothing to draw if there are no stats.
  if (stats.isEmpty) return ISet();

  // ── Step 0: Filter by minimum frequency, but always keep the played move ──

  // Build a list of moves that meet the frequency threshold,
  // plus the played move if it is present in the original stats.
  final filteredStats = <OpeningMoveStat>[];
  OpeningMoveStat? playedStat;

  for (final stat in stats) {
    final isPlayed = stat.moveUci == playedUci;
    if (isPlayed) {
      playedStat = stat;
    }
    if (stat.totalGames >= minFrequency || isPlayed) {
      filteredStats.add(stat);
    }
  }

  // If after filtering there are no moves at all, nothing to draw.
  if (filteredStats.isEmpty) return ISet();

  // ── Step 1: Sort candidates by win% descending, break ties by game volume ──

  final sorted = [...filteredStats]
    ..sort((a, b) {
      final wa = a.winRateFor(isWhiteTurn: isWhiteTurn);
      final wb = b.winRateFor(isWhiteTurn: isWhiteTurn);
      final cmp = wb.compareTo(wa);
      // Secondary sort: more games = more reliable statistic → show first.
      return cmp != 0 ? cmp : b.totalGames.compareTo(a.totalGames);
    });

  // ── Step 2: Take top-N, but always guarantee the played move is present ──

  var candidates = sorted.take(maxCandidates).toList();

  if (playedUci != null &&
      playedStat != null &&
      !candidates.any((s) => s.moveUci == playedUci)) {
    // The played move did not make it into the top-N: swap out the last slot.
    // We know playedStat is not null here.
    candidates = [...candidates.take(maxCandidates - 1), playedStat];
  }

  if (candidates.isEmpty) return ISet();

  // ── Step 3: Compute the win-% for the played move (reference point) ──

  // When no played move is given, treat the worst candidate as the reference
  // so that all arrows receives the "green" color.
  final playedWinPct = playedUci == null
      ? candidates.last.winRateFor(isWhiteTurn: isWhiteTurn)
      : (candidates
                .where((s) => s.moveUci == playedUci)
                .firstOrNull
                ?.winRateFor(isWhiteTurn: isWhiteTurn) ??
            candidates.first.winRateFor(isWhiteTurn: isWhiteTurn));

  // ── Step 4: Compute min/max for normalization ──

  final winPcts = candidates
      .map((s) => s.winRateFor(isWhiteTurn: isWhiteTurn))
      .toList();
  final maxWinPct = winPcts.reduce((a, b) => a > b ? a : b);
  final minWinPct = winPcts.reduce((a, b) => a < b ? a : b);

  // Edge-case: if the best candidate has 0% wins, drawing arrows is misleading.
  if (maxWinPct == 0) return ISet();

  // Range used for normalization.  When all candidates have the same win%,
  // range == 0 → treat all as equally strong (normalized = 1.0).
  final range = maxWinPct - minWinPct;

  // ── Step 5: Build one Arrow per candidate ──

  final shapes = candidates.map((s) {
    final winPct = s.winRateFor(isWhiteTurn: isWhiteTurn);
    final isPlayed = s.moveUci == playedUci;

    // normalized score in [0, 1] relative to the candidate set's own range.
    // Using min-max normalization instead of dividing by the absolute max
    // amplifies visual differences when candidates are numerically close.
    final normalized = range == 0 ? 1.0 : (winPct - minWinPct) / range;

    // Arrow width: scale in [0.20, 1.00].
    // The thickest arrow belongs to the move with the highest win%.
    final scale = 0.20 + 0.80 * normalized;

    // Arrow color: blue = played, green = better-or-equal, grey = worse.
    final Color baseColor;
    if (isPlayed) {
      baseColor = Colors.orange;
    } else if (winPct >= playedWinPct) {
      baseColor = Colors.blue;
    } else {
      baseColor = Colors.grey;
    }

    // The played move gets slightly higher opacity so it stands out clearly
    // even when it is not the thickest arrow.
    final double opacity = isPlayed ? 0.85 : 0.70;

    return Arrow(
      orig: Square.fromName(s.moveUci.substring(0, 2)),
      dest: Square.fromName(s.moveUci.substring(2, 4)),
      color: baseColor.withValues(alpha: opacity),
      scale: scale,
    );
  }).toList();

  return ISet(shapes);
}
