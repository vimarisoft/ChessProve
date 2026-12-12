// domain/entities/opening_improvement_move.dart

import 'package:freezed_annotation/freezed_annotation.dart';

part 'opening_improvement_move.freezed.dart';
part 'opening_improvement_move.g.dart';

/// Represents a single opening position where the user's move choice could
/// be improved, as shown on the Opening Improvement screen.
///
/// Each instance aggregates all games where the user reached [fenBefore] and
/// played [playedUci], so [occurrences] ≥ 1.
///
/// ## ECO fields
///
/// The six `display*` / `eco*` fields are populated via a LEFT JOIN against
/// [FenOpeningInfos] in [OpeningImprovementDao] and computed during game
/// import by [ImportOpeningMoveStatsUseCase].
///
/// They are all nullable because:
///   - A position may not yet have an associated [FenOpeningInfo] row (e.g.
///     the import has not run since the table was introduced).
///   - Positions deep in unusual lines may have no ECO code at all.
///
/// See [FenOpeningInfo] for the full field documentation.
@freezed
abstract class OpeningImprovementMove with _$OpeningImprovementMove {
  const OpeningImprovementMove._();

  const factory OpeningImprovementMove({
    // ── Position ───────────────────────────────────────────────────────────
    required String fenBefore,

    // ── Move played by user ────────────────────────────────────────────────
    required String playedSan,
    required String playedUci,

    // ── Aggregation ────────────────────────────────────────────────────────
    required int occurrences,
    required bool userIsWhite,

    // ── Stats of the move the user played ─────────────────────────────────
    required int playedWhite,
    required int playedDraws,
    required int playedBlack,

    // ── Best available move at this position ──────────────────────────────
    required double bestWinPct,
    required String bestMoveUci,
    required String bestMoveSan,

    // ── ECO classification (from fen_opening_infos via LEFT JOIN) ─────────

    /// Best available ECO code: globalEco if present, otherwise fallback
    /// from the last known ECO in the game sequence.
    String? displayEco,

    /// Human-readable name for [displayEco].
    String? displayName,

    /// ECO group code (first code of the opening family, e.g. "B20").
    String? ecoGroup,

    /// Human-readable name of the opening family (e.g. "Sicilian Defence").
    String? ecoGroupName,

    /// Broad pedagogical category key (e.g. "semi_open").
    String? ecoSuperGroup,

    /// Display name of the super-group (e.g. "Semi-Open Openings").
    String? ecoSuperGroupName,
  }) = _OpeningImprovementMove;

  factory OpeningImprovementMove.fromJson(Map<String, dynamic> json) =>
      _$OpeningImprovementMoveFromJson(json);

  // ── Computed getters ───────────────────────────────────────────────────────
  // ── Identity ───────────────────────────────────────────────────────────────

  /// Stable identity key for this improvement item.
  ///
  /// Two items refer to the same opening position+move combination when they
  /// share the same [fenBefore] and [playedUci], regardless of aggregated
  /// stats or ECO metadata that may change between imports.
  ///
  /// Used by the adaptive list to determine which row is currently selected
  /// in the tablet detail panel.
  String get id => '${fenBefore}_$playedUci';

  /// Win rate of the move the user actually played, from their perspective.
  double get playedWinPct {
    final total = playedWhite + playedDraws + playedBlack;
    if (total == 0) return 0;
    return userIsWhite ? playedWhite / total : playedBlack / total;
  }

  /// How much better the best available move is vs the played move.
  /// Clamped to [0, 1] — negative margins (user played the best move)
  /// are treated as zero.
  double get margin => (bestWinPct - playedWinPct).clamp(0.0, 1.0);

  /// True when the user played the statistically optimal move.
  bool get isOptimal => margin == 0.0;
}
