// domain/entities/fen_opening_info.dart

import 'package:freezed_annotation/freezed_annotation.dart';

part 'fen_opening_info.freezed.dart';
part 'fen_opening_info.g.dart';

/// Stores the computed opening classification for a single chess position
/// identified by its FEN string.
///
/// ## Motivation
///
/// The Lichess opening explorer returns ECO data at two levels per stat row:
///
/// | Field         | Meaning                                           |
/// |---------------|---------------------------------------------------|
/// | `globalEco`   | ECO of the **current** position (may be null)     |
/// | `globalName`  | Name of the **current** position (may be null)    |
/// | `eco`         | ECO of the position **after** a specific move     |
/// | `name`        | Name after a specific move                        |
///
/// For positions deep in a line the `globalEco`/`globalName` can be null
/// because the position is not a named ECO entry.  In that case we propagate
/// the last known ECO encountered while walking the move sequence forward —
/// the "fallback" ECO.
///
/// Storing this per-FEN (rather than redundantly in every `opening_move_stat`
/// row) keeps the schema normalized: the same FEN always has the same
/// classification, regardless of the filter combination used when the stats
/// were fetched.
///
/// ## Fields
///
/// - [fen]              — primary key; the position in FEN notation.
/// - [displayEco]       — best available ECO code: `globalEco` if present,
///                        otherwise the last known ECO from the game sequence.
///                        Null only when no ECO has ever been seen for the
///                        entire sequence up to this point.
/// - [displayName]      — corresponding opening name for [displayEco].
/// - [ecoGroup]         — first code of the semantically coherent ECO range
///                        (e.g. "B20" for the entire Sicilian family).
///                        Computed by [ecoGroup()] in `eco_utils.dart`.
/// - [ecoGroupName]     — human-readable name of [ecoGroup]
///                        (e.g. "Sicilian Defence").
/// - [ecoSuperGroup]    — broad pedagogical category key:
///                        'flank' | 'english' | 'indian_flank' |
///                        'semi_open' | 'open' | 'closed'
/// - [ecoSuperGroupName]— display name of [ecoSuperGroup]
///                        (e.g. "Semi-Open Openings").
/// - [dateCalculated]   — UTC timestamp when these fields were last computed.
///                        Used to invalidate cached entries when the
///                        classification logic changes.
@freezed
abstract class FenOpeningInfo with _$FenOpeningInfo {
  const FenOpeningInfo._();

  const factory FenOpeningInfo({
    // ── Primary key ────────────────────────────────────────────────────────
    required String fen,

    // ── Display ECO (with fallback propagation) ────────────────────────────
    String? displayEco,
    String? displayName,

    // ── Semantic group ─────────────────────────────────────────────────────
    String? ecoGroup,
    String? ecoGroupName,

    // ── Broad super-group ──────────────────────────────────────────────────
    String? ecoSuperGroup,
    String? ecoSuperGroupName,

    // ── Metadata ───────────────────────────────────────────────────────────
    required DateTime dateCalculated,
  }) = _FenOpeningInfo;

  factory FenOpeningInfo.fromJson(Map<String, dynamic> json) =>
      _$FenOpeningInfoFromJson(json);
}
