// lib/presentation/shared/widgets/opening_stats_table_widget.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/domain/entities/opening_move_stat_extensions.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_constants.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';

// ── OpeningStatsTableWidget ───────────────────────────────────────────────────

/// A collapsible table that displays Lichess opening-explorer statistics for
/// a set of candidate moves.
///
/// ## Layout
///
/// The widget is divided into two visual zones:
///
///   ┌──────────────────────────────────────────────────────────┐
///   │  📖  B45 · Sicilian, Taimanov           [label] [chevron]│  ← ECO badge row (always visible)
///   │  Move    %     Games   %Win  %Draw  %Lose      │  ← column header (always visible)
///   ├──────────────────────────────────────────────────────────┤
///   │  e4      54%   120k    52%   30%    18%        │  ╮
///   │  d4      30%    80k    48%   31%    21%        │  ├ rows (collapsible)
///   │  …                                             │  ╯
///   └──────────────────────────────────────────────────────────┘
///
/// The column header row is the **non-collapsible anchor**: it stays visible
/// even when the rows are hidden, giving the user context about what collapsed.
/// This saves more vertical space than hiding only the data rows would suggest,
/// because it avoids the need for a separate "Stats" section title widget.
///
/// ## Collapse behavior
///
/// The chevron in the header row toggles local `_expanded` state.  The rows
/// animate in/out via [AnimatedCrossFade].  State is local to the widget
/// instance and is reset when the widget is removed from the tree.
///
/// ## Width
///
/// The widget expands to fill the horizontal space provided by its parent via
/// `double.infinity`.  No `MediaQuery` call is made, so it renders correctly
/// in both portrait full-width columns and narrower landscape side-panels.
///
/// ## Scrollable rows
///
/// When expanded, the data rows live inside a [SingleChildScrollView] constrained
/// by [maxHeight], so a long move list never pushes sibling widgets off-screen.
///
/// ## Parameters
///
/// - [stats]              Moves to display, **already sorted** by the caller.
/// - [isWhiteTurn]        Which side's win rate to use for %Win / %Lose columns.
/// - [playedUci]          UCI of the move the user played (tinted row + icon).
///                        Pass `null` for pure exploration.
/// - [wasCorrect]         Trainer feedback result; controls tint color and
///                        ✓/✗ icon on the played row.  `null` = neutral tint.
/// - [label]              Optional heading text shown in the header row next to
///                        the chevron.  Pass `null` to omit.
/// - [maxHeight]          Maximum height of the scrollable rows area (default
///                        260 dp).  Increase on tablets or landscape layouts.
/// - [ecoSuperGroupName]  Broad pedagogical category (e.g. "Semi-Open Openings").
/// - [ecoGroupName]       Opening family name (e.g. "Sicilian Defence").
/// - [displayEco]         Best available ECO code (e.g. "B45").
/// - [displayName]        Opening name for [displayEco].
class OpeningStatsTableWidget extends ConsumerStatefulWidget {
  // ── Constructor ─────────────────────────────────────────────────────────────

  const OpeningStatsTableWidget({
    super.key,
    required this.stats,
    required this.isWhiteTurn,
    this.playedUci,
    this.wasCorrect,

    this.label,
    this.maxHeight = 260,
    // ECO hierarchy — all optional; provided by callers that have
    // FenOpeningInfo available (e.g. opening_position_detail_screen).
    // When null the badge falls back to globalEco/globalName from stats.
    this.ecoSuperGroupName,
    this.ecoGroupName,
    this.displayEco,
    this.displayName,
  });

  // ── Fields ──────────────────────────────────────────────────────────────────

  /// Sorted list of move statistics to display.
  final List<OpeningMoveStat> stats;

  /// Whether to read white's win rate (`true`) or black's (`false`).
  final bool isWhiteTurn;

  /// UCI string of the move played by the user, or `null` in exploration mode.
  final String? playedUci;

  /// Trainer feedback: `true` = correct, `false` = incorrect, `null` = none.
  ///
  /// Only affects the background tint and icon of the [playedUci] row.
  /// Has no effect when [playedUci] is `null`.
  final bool? wasCorrect;

  /// Optional heading text rendered in the collapsible header row.
  final String? label;

  /// Maximum height of the scrollable rows area in logical pixels.
  final double maxHeight;

  // ── ECO hierarchy fields (optional) ─────────────────────────────────────────
  //
  // When provided these take priority over [OpeningMoveStat.globalEco] /
  // [globalName] for the ECO badge.  All nullable — absent = fall back to
  // stat-level fields.

  /// Broad pedagogical category (e.g. "Semi-Open Openings").
  final String? ecoSuperGroupName;

  /// Opening family name (e.g. "Sicilian Defence").
  final String? ecoGroupName;

  /// Best available ECO code for this position (e.g. "B45").
  final String? displayEco;

  /// Opening name for [displayEco] (e.g. "Sicilian Defense, Taimanov").
  final String? displayName;

  @override
  ConsumerState<OpeningStatsTableWidget> createState() =>
      _OpeningStatsTableWidgetState();
}

class _OpeningStatsTableWidgetState
    extends ConsumerState<OpeningStatsTableWidget> {
  // The rows start expanded.  Toggling collapses/expands them with an
  // AnimatedCrossFade so the transition feels smooth.
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // Compute the best move UCI from the stats list so _MoveRow can mark it.
    final bestMoveUci = widget.stats.bestMoveUciFor(
      widget.isWhiteTurn,
      minFrequency: minFreqInOpeningStats,
    );

    // Sort a local copy by total games descending for display order.
    final rows = [...widget.stats]
      ..sort((a, b) => b.totalGames.compareTo(a.totalGames));

    // ── Resolve ECO display fields ───────────────────────────────────────────
    // Prefer caller-supplied FenOpeningInfo fields; fall back to stat-level
    // globalEco / globalName for callers that lack FenOpeningInfo (e.g. trainer).
    final resolvedEco =
        widget.displayEco ?? (rows.isNotEmpty ? rows.first.globalEco : null);
    final resolvedName =
        widget.displayName ?? (rows.isNotEmpty ? rows.first.globalName : null);
    final showEcoBadge =
        rows.isNotEmpty &&
        (widget.ecoSuperGroupName != null ||
            widget.ecoGroupName != null ||
            resolvedEco != null ||
            resolvedName != null);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        // Semantic surface color adapts to both light and dark themes.
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── ECO badge (always visible) ─────────────────────────────────
          // Shown above the header row so the opening name is visible even
          // when the data rows are collapsed.
          if (showEcoBadge)
            _EcoHeader(
              ecoSuperGroupName: widget.ecoSuperGroupName,
              ecoGroupName: widget.ecoGroupName,
              eco: resolvedEco,
              name: resolvedName,
              cs: cs,
            ),

          // ── Column header row + chevron toggle ────────────────────────
          // The header row is the non-collapsible anchor.  The chevron sits
          // at the right end of the same row to save vertical space.
          _CollapsibleHeader(
            cs: cs,
            label: widget.label,
            expanded: _expanded,
            onToggle: () => setState(() => _expanded = !_expanded),
          ),

          // ── Collapsible data rows ──────────────────────────────────────
          // AnimatedCrossFade animates the transition between expanded and
          // collapsed states.  The secondChild is a zero-height SizedBox so
          // the container collapses fully when rows are hidden.
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState: _expanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: widget.maxHeight),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: rows
                      .map(
                        (s) => _MoveRow(
                          stat: s,
                          isWhiteTurn: widget.isWhiteTurn,
                          isPlayed: s.moveUci == widget.playedUci,
                          isBest: s.moveUci == bestMoveUci,
                          wasCorrect: widget.wasCorrect,
                          cs: cs,
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

// ── Private sub-widgets ───────────────────────────────────────────────────────

/// Combined column-header row and chevron toggle button.
///
/// Keeping the header and the chevron in the same row means the table header
/// labels (Move, %, Games, %Win, %Draw, %Lose) remain visible even when the
/// data rows are collapsed — giving the user context about what is hidden.
///
/// The optional [label] is rendered as a small icon+text pair on the left,
/// matching the previous [_SectionLabel] style.
class _CollapsibleHeader extends StatelessWidget {
  const _CollapsibleHeader({
    required this.cs,
    required this.expanded,
    required this.onToggle,
    this.label,
  });

  final ColorScheme cs;
  final bool expanded;
  final VoidCallback onToggle;

  /// Optional section label shown to the left of the column headers.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final headerStyle = TextStyle(color: cs.onSurfaceVariant, fontSize: 11);

    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            // ── Optional label ───────────────────────────────────────────
            if (label != null) ...[
              Icon(Icons.history, color: cs.onSurfaceVariant, size: 14),
              const SizedBox(width: 4),
              Text(label!, style: headerStyle),
              const SizedBox(width: 8),
            ],

            // ── Column header labels ─────────────────────────────────────
            // These mirror the fixed-width columns in [_MoveRow] exactly so
            // headers and data stay aligned regardless of content.
            const SizedBox(width: 52), // SAN column — no header text
            SizedBox(width: 38, child: Text('%', style: headerStyle)),
            Expanded(child: Text(l10n.games, style: headerStyle)),
            SizedBox(
              width: 38,
              child: Text(
                l10n.pctWinShort,
                textAlign: TextAlign.center,
                style: headerStyle,
              ),
            ),
            SizedBox(
              width: 38,
              child: Text(
                l10n.pctDrawShort,
                textAlign: TextAlign.center,
                style: headerStyle.copyWith(
                  color: cs.onSurfaceVariant.withValues(alpha: 0.6),
                ),
              ),
            ),
            SizedBox(
              width: 38,
              child: Text(
                l10n.pctLossShort,
                textAlign: TextAlign.center,
                style: headerStyle.copyWith(
                  color: cs.onSurfaceVariant.withValues(alpha: 0.6),
                ),
              ),
            ),
            const SizedBox(width: 20), // icon column spacer
            // ── Chevron ──────────────────────────────────────────────────
            // Rotates 180° when expanded so it always points toward the
            // direction the rows will move on the next tap.
            AnimatedRotation(
              turns: expanded ? 0.5 : 0.0,
              duration: const Duration(milliseconds: 250),
              child: Icon(
                Icons.expand_more,
                color: cs.onSurfaceVariant,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ECO badge displayed above the column header row.
///
/// Renders the full opening hierarchy on a **single line** using " · " as
/// separator, showing only the non-null levels:
///
///   📖  Semi-Open · Sicilian Defence · B45 · Sicilian, Taimanov
///   📖  Sicilian Defence · B20
///   📖  B06 · Pirc Defence          (no super-group available)
///   📖  Open Openings           (only super-group known)
///
/// Long names are truncated with an ellipsis so the badge never wraps to a
/// second line and never overflows its container.
///
/// All four parameters are nullable and independent — the badge is not
/// rendered at all when every field is null (caller guards with `if (showEcoBadge)`).
class _EcoHeader extends StatelessWidget {
  const _EcoHeader({
    required this.ecoSuperGroupName,
    required this.ecoGroupName,
    required this.eco,
    required this.name,
    required this.cs,
  });

  /// Broad pedagogical category (e.g. "Semi-Open Openings").
  final String? ecoSuperGroupName;

  /// Opening family name (e.g. "Sicilian Defence").
  final String? ecoGroupName;

  /// ECO code for this position (e.g. "B45").
  final String? eco;

  /// Specific opening name for [eco] (e.g. "Sicilian, Taimanov").
  final String? name;

  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    // Build the display text from whatever hierarchy levels are available.
    // ecoGroupName is omitted when it would duplicate the specific name to
    // avoid redundancy like "Sicilian Defence · Sicilian Defence · B20".
    final parts = <String>[
      ?ecoSuperGroupName,
      if (ecoGroupName != null && ecoGroupName != name) ecoGroupName!,
      ?eco,
      ?name,
    ];

    if (parts.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        // secondaryContainer gives a subtle chip-like appearance that adapts
        // automatically to light and dark themes without hardcoded colors.
        color: cs.secondaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.menu_book_outlined,
            size: 13,
            color: cs.onSecondaryContainer,
          ),
          const SizedBox(width: 5),
          // Flexible + overflow:ellipsis ensures the badge never wraps or
          // overflows on narrow screens.
          Flexible(
            child: Text(
              parts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: cs.onSecondaryContainer,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── _MoveRow ──────────────────────────────────────────────────────────────────

/// A single move row in the statistics table.
///
/// Visual semantics:
///
/// | Condition             | Row tint                  | Right icon   |
/// |-----------------------|---------------------------|--------------|
/// | Played + correct      | green (alpha 0.12)        | ✓ green      |
/// | Played + incorrect    | red (alpha 0.10)          | ✗ red        |
/// | Played + no feedback  | primary (alpha 0.10)      | person icon  |
/// | Best (not played)     | none                      | ★ amber      |
/// | Other                 | none                      | —            |
///
/// The SAN text of the best move is rendered in `colorScheme.primary` bold;
/// all others use `colorScheme.onSurface` with normal weight.
class _MoveRow extends StatelessWidget {
  const _MoveRow({
    required this.stat,
    required this.isWhiteTurn,
    required this.isPlayed,
    required this.isBest,
    required this.wasCorrect,
    required this.cs,
  });

  final OpeningMoveStat stat;
  final bool isWhiteTurn;

  /// True when this row corresponds to the move the user played.
  final bool isPlayed;

  /// True when this row corresponds to the statistically best move.
  final bool isBest;

  /// Trainer feedback result; `null` in exploration/detail mode.
  final bool? wasCorrect;

  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    // ── Derived values ───────────────────────────────────────────────────────

    final winRate = stat.winRateFor(isWhiteTurn: isWhiteTurn);
    final drawRate = stat.totalGames == 0 ? 0.0 : stat.draws / stat.totalGames;
    final lossRate = isWhiteTurn
        ? (stat.totalGames == 0 ? 0.0 : stat.black / stat.totalGames)
        : (stat.totalGames == 0 ? 0.0 : stat.white / stat.totalGames);

    // ── Row background tint ──────────────────────────────────────────────────

    final Color rowColor;
    if (isPlayed) {
      if (wasCorrect == true) {
        rowColor = Colors.greenAccent.withValues(alpha: 0.12);
      } else if (wasCorrect == false) {
        rowColor = Colors.redAccent.withValues(alpha: 0.10);
      } else {
        // Exploration / detail mode: neutral primary tint.
        rowColor = cs.primary.withValues(alpha: 0.10);
      }
    } else {
      rowColor = Colors.transparent;
    }

    // ── SAN text style ───────────────────────────────────────────────────────

    final Color sanColor = (isPlayed || isBest) ? cs.primary : cs.onSurface;
    final FontWeight sanWeight = (isPlayed || isBest)
        ? FontWeight.bold
        : FontWeight.normal;

    // ── Trailing icon ────────────────────────────────────────────────────────

    Widget trailingIcon;
    if (isPlayed) {
      if (wasCorrect == true) {
        trailingIcon = Icon(Icons.check, size: 14, color: Colors.greenAccent);
      } else if (wasCorrect == false) {
        trailingIcon = Icon(Icons.close, size: 14, color: Colors.redAccent);
      } else {
        trailingIcon = Icon(Icons.person, size: 16, color: cs.primary);
      }
    } else if (isBest) {
      trailingIcon = const Icon(Icons.star, size: 12, color: Colors.amber);
    } else {
      trailingIcon = const SizedBox.shrink();
    }

    // ── Layout ───────────────────────────────────────────────────────────────

    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: rowColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        child: Row(
          children: [
            // SAN notation — fixed width keeps columns aligned across all rows.
            SizedBox(
              width: 52,
              child: Text(
                stat.moveSan,
                style: TextStyle(
                  color: sanColor,
                  fontWeight: sanWeight,
                  fontFamily: 'monospace',
                  fontSize: 13,
                ),
              ),
            ),
            // Percentage of games where this move was played.
            SizedBox(
              width: 38,
              child: Text(
                stat.playedRate.formatPercent(),
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
              ),
            ),
            // Total game count — expands to fill remaining horizontal space.
            Expanded(
              child: Text(
                stat.totalGames.formatMk,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
              ),
            ),
            // Win percentage for the side to move.
            SizedBox(
              width: 38,
              child: _PctCell(value: winRate, color: cs.primary),
            ),
            // Draw percentage.
            SizedBox(
              width: 38,
              child: _PctCell(value: drawRate, color: cs.onSurfaceVariant),
            ),
            // Loss percentage for the side to move.
            SizedBox(
              width: 38,
              child: _PctCell(value: lossRate, color: cs.error),
            ),
            // Icon column — fixed width for alignment.
            SizedBox(width: 20, child: trailingIcon),
          ],
        ),
      ),
    );
  }
}

// ── _PctCell ──────────────────────────────────────────────────────────────────

/// Compact percentage cell with consistent centre alignment.
///
/// Uses [ColorScheme] colors so readability is guaranteed on both light and
/// dark themes.
class _PctCell extends StatelessWidget {
  const _PctCell({required this.value, required this.color});

  /// Win/draw/loss rate in [0.0, 1.0].
  final double value;

  /// Text color — should be a [ColorScheme] token from the parent widget.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      value.formatPercent(),
      textAlign: TextAlign.center,
      style: TextStyle(color: color, fontSize: 11),
    );
  }
}
