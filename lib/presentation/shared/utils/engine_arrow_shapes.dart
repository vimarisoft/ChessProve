// lib/presentation/shared/utils/arrow_shapes.dart
// lib/presentation/shared/utils/arrow_shapes.dart

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';

// ── Public API ────────────────────────────────────────────────────────────────

/// Builds a set of [Arrow] shapes from a list of [EngineVariant]s, where
/// each arrow's width is proportional to the variant's relative score.
///
/// This helper is screen-agnostic and can be reused by any screen that needs
/// to visualize multiple engine lines on the board (habit trainer, opening
/// detail, blunder board, etc.).
///
/// ### Width scaling
///
/// Arrow widths are linearly interpolated between [minWidth] and [maxWidth]
/// based on each variant's score relative to the best score in the list.
/// The formula for variant *i* is:
///
/// ```
/// ratio  = score_i / score_best    (clamped to [0, 1])
/// width  = minWidth + (maxWidth − minWidth) × ratio
/// ```
///
/// ### color palette
///
/// The palette is applied in rank order (best move first):
///
/// | Rank | Default color      |
/// |------|---------------------|
/// | 1    | [Colors.greenAccent]      |
/// | 2    | [Colors.orangeAccent]     |
/// | 3    | [Colors.redAccent]        |
/// | 4+   | [Colors.blueGrey]         |
///
/// A fully custom [colors] list can be supplied to override the defaults.
///
/// ### Parameters
///
/// * result.[variants] — the list of [EngineVariant]s, expected to be sorted from
///   best (rank 1) to worst.  Variants with an empty or invalid UCI line are
///   silently skipped.
/// * [colors] — optional per-rank color override.  If the list is shorter
///   than [variants], the last color is repeated.
/// * [minWidth] — minimum arrow width applied to the weakest variant.
/// * [maxWidth] — maximum arrow width applied to the strongest variant.
///
/// Returns an [ISet] of [Shape] suitable for [ChessBoardWidget.shapes].
ISet<Shape> buildProportionalArrows({
  required List<EngineVariant> variants,
  List<Color>? colors,
  double minWidth = kArrowMinWidth,
  double maxWidth = kArrowMaxWidth,
}) {
  if (variants.isEmpty) return ISet();

  final palette = colors ?? _kDefaultPalette;

  // Determine the reference score (best move, rank 1).
  // We use absolute centipawn scores; mate scores are mapped to a sentinel.
  final scores = variants.map((variant) => variant.compCentipawns).toList();
  final bestScore = scores.first.toDouble();
  final worstScore = scores.last.toDouble();
  // Range used for normalization.  When all candidates have the same win%,
  // range == 0 → treat all as equally strong (normalized = 1.0).
  double range = bestScore - worstScore;

  final shapes = <Shape>{};

  for (var i = 0; i < variants.length; i++) {
    final uciLine = variants[i].uciLine.trim();
    if (uciLine.isEmpty) continue;

    final firstMove = uciLine.split(' ').first;
    if (firstMove.length < 4) continue; // malformed UCI — skip

    // In dartchess 0.11.x, Square.fromName returns a non-nullable Square and
    // throws ArgumentError if the algebraic name is invalid.
    // We rely on the fact that UCI strings in this context are well-formed.
    Square fromSquare;
    Square toSquare;
    try {
      fromSquare = Square.fromName(firstMove.substring(0, 2));
      toSquare = Square.fromName(firstMove.substring(2, 4));
    } on ArgumentError {
      continue; // invalid square name, skip this variant
    }

    // normalized score in [0, 1] relative to the candidate set's own range.
    // Using min-max normalization instead of dividing by the absolute max
    // amplifies visual differences when candidates are numerically close.
    double score = scores[i].toDouble();
    //In Lc0, variants are ordered by what Lc0 consider are the best order (by Q, number of visits... whatever)
    //But cps don't need to be in that order.  Keep  Lc0 criteria and adjust cp.
    if (score < worstScore) score = worstScore + 1;
    if (score > bestScore) score = bestScore - 1;
    if (range < 0) range = 0;

    final normalized = range == 0 ? 1.0 : (score - worstScore) / range;

    // Arrow width: scale in [0.20, 1.00].
    // The thickest arrow belongs to the move with the highest win%.
    final scale = 0.20 + 0.80 * normalized;

    // Compute width proportional to the variant's score vs the best score.
    final ratio = bestScore > 0
        ? (scores[i].toDouble() / bestScore).clamp(0.0, 1.0)
        : (i == 0 ? 1.0 : 0.0); // all scores ≤ 0: only the top gets full width

    final width = minWidth + (maxWidth - minWidth) * ratio;

    // color: pick from palette, repeat last entry if palette is exhausted.
    final colorIndex = i.clamp(0, palette.length - 1);
    final color = palette[colorIndex];

    // Arrow width is encoded in the alpha channel of the color so that
    // thicker (more important) moves appear more opaque and thinner moves are
    // more transparent.
    final alphaColor = color.withValues(
      alpha: _widthToAlpha(width, minWidth: minWidth, maxWidth: maxWidth),
    );

    shapes.add(
      Arrow(color: alphaColor, orig: fromSquare, dest: toSquare, scale: scale),
    );
  }

  return ISet(shapes);
}

/// Builds a single highlighted arrow for a specific UCI move.
///
/// Useful for marking the player's guess, the played move, or the engine's
/// best move with a distinct color outside of the proportional set.
///
/// Returns an empty set if [uci] is null, malformed, or contains invalid
/// square names.
ISet<Shape> buildSingleArrow({required String? uci, required Color color}) {
  if (uci == null || uci.length < 4) return ISet();

  Square fromSquare;
  Square toSquare;
  try {
    fromSquare = Square.fromName(uci.substring(0, 2));
    toSquare = Square.fromName(uci.substring(2, 4));
  } on ArgumentError {
    return ISet(); // invalid square names
  }

  return ISet({Arrow(color: color, orig: fromSquare, dest: toSquare)});
}

// ── Constants ─────────────────────────────────────────────────────────────────

/// Minimum arrow width (applied to the weakest variant in the set).
const double kArrowMinWidth = 4.0;

/// Maximum arrow width (applied to the strongest variant in the set).
const double kArrowMaxWidth = 16.0;

// ── Private helpers ───────────────────────────────────────────────────────────

/// Default rank-ordered color palette for [buildProportionalArrows].
///
/// Cannot be `const` because Flutter's [MaterialAccentColor] and [MaterialColor]
/// instances are not compile-time constants.
final List<Color> _kDefaultPalette = [
  Colors.blue.shade300, // rank 1 — best move (lightest)
  Colors.blue.shade500, // rank 2 (medium-light)
  Colors.blue.shade700, // rank 3 (medium-dark)
  Colors.blue.shade900, // rank 4+ (darkest)
];

/// Converts a raw width value to an alpha level in [0.0, 1.0] for the
/// alpha-encoding workaround described in [buildProportionalArrows].
///
/// The minimum alpha [kArrowMinAlpha] prevents arrows from being invisible
/// even for the weakest variant.
double _widthToAlpha(
  double width, {
  required double minWidth,
  required double maxWidth,
}) {
  const minAlpha = 0.35; // keep all arrows visible
  if (maxWidth <= minWidth) return 1.0;
  final ratio = (width - minWidth) / (maxWidth - minWidth);
  return minAlpha + (1.0 - minAlpha) * ratio;
}
