// presentation/shared/widgets/blunder_analysis_panel.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/entities/game_move_annotation.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';
import 'package:chess_prove/presentation/shared/widgets/blunder_type_badge.dart'
    show BlunderTypeBadge;
import 'package:chess_prove/presentation/shared/widgets/move_tags_view.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderAnalysisPanel
// ─────────────────────────────────────────────────────────────────────────────

/// A single collapsible panel presenting everything there is to know about
/// one error position: the move itself, its error type, every classification
/// tag, the evaluation swing that caused it, the clock, and the Lichess
/// judgment/variation.
/// Deliberately excludes training statistics (times seen / success rate) —
/// those are app-generated data, not analysis of the error itself, and live
/// in the separate [BlunderTrainingStatsRow].
///
/// ## Layout
///
/// ```
/// ┌───────────────────────────────────────────┐
/// │ 23...Rxc8?? [error-type badge] ⌄          │ ← anchor row, always visible
/// │ ───────────────────────────────────────── │ ← collapsible body
/// │ Loss: −4.12 ♟ (0.00 ➜ −4.12)              │
/// │ Time after playing: 3:45                  │
/// │ Comment: "..."                            │
/// │ Suggested variation: ...                  │
/// │ ───────────────────────────────────────── │
/// │ Classification: tags grouped by category  │
/// └───────────────────────────────────────────┘
/// ```
///
/// Follows the same expand/collapse pattern as [GameInfoHeader]: the anchor
/// row (move label + type badge) is always shown; tapping it toggles the
/// body via [AnimatedCrossFade]. Starts expanded by default.
///
/// The whole panel renders as a single [Container] — one background, one
/// border — rather than nesting separately-styled sub-cards, so the eval,
/// clock and Lichess sections read as one coherent block.
///
/// Callers are responsible for deciding *when* the panel is shown at all
/// (e.g. only while the board sits at the error position) — this widget
/// only decides *how much* of its own content to show once rendered.
class BlunderAnalysisPanel extends StatefulWidget {
  /// The move whose analytical data is displayed.
  final GameMove gameMove;

  //// The annotation attached to [gameMove]. May be null when the move has
  /// not yet been annotated — the badge, the tags and the lost-opportunity
  /// eval chain are simply omitted in that case.
  final GameMoveAnnotation? annotation;

  /// Whether the body starts expanded. Defaults to `true`.
  final bool initiallyExpanded;

  const BlunderAnalysisPanel({
    super.key,
    required this.gameMove,
    required this.annotation,
    this.initiallyExpanded = true,
  });

  @override
  State<BlunderAnalysisPanel> createState() => _BlunderAnalysisPanelState();
}

class _BlunderAnalysisPanelState extends State<BlunderAnalysisPanel> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final gameMove = widget.gameMove;
    final annotation = widget.annotation;

    final hasEval = gameMove.evalBefore != null && gameMove.evalAfter != null;
    final hasClock = gameMove.clockAfterLabel != null;
    final hasLichess =
        gameMove.judgmentComment != null || gameMove.variation != null;
    final tags = annotation?.tags ?? const <MoveTag>{};
    final hasBody = tags.isNotEmpty || hasEval || hasClock || hasLichess;

    // Nothing at all to show — render nothing rather than an empty shell.
    if (!hasBody) return const SizedBox.shrink();

    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _anchorRow(context, gameMove, hasBody),
          if (hasBody)
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: _expanded
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              firstChild: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _body(
                  gameMove,
                  annotation,
                  tags,
                  hasEval,
                  hasClock,
                  hasLichess,
                ),
              ),
              secondChild: const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }

  // ── Anchor row ─────────────────────────────────────────────────────────────

  /// Move label + error-type badge, always visible. Tappable (with a
  /// chevron) to expand/collapse the body, mirroring [GameInfoHeader].
  /// No chevron when there is no body to expand. The badge is not
  /// interactive here: the tap belongs to the row, and the body already
  /// lists every tag.
  Widget _anchorRow(BuildContext context, GameMove gameMove, bool hasBody) {
    final row = Row(
      children: [
        Expanded(
          child: Text(
            gameMove.moveLabel,
            style: const TextStyle(fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        BlunderTypeBadge(gameMove: gameMove, interactive: false),
        if (hasBody) ...[
          const SizedBox(width: 4),
          AnimatedRotation(
            turns: _expanded ? 0.5 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: Icon(
              Icons.expand_more,
              size: 20,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );

    if (!hasBody) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => setState(() => _expanded = !_expanded),
      child: row,
    );
  }

  // ── Collapsible body ─────────────────────────────────────────────────────

  Widget _body(
    GameMove gameMove,
    GameMoveAnnotation? annotation,
    Set<MoveTag> tags,
    bool hasEval,
    bool hasClock,
    bool hasLichess,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasEval) _EvalLossLine(gameMove: gameMove, annotation: annotation),
        if (hasClock) _ClockLine(gameMove: gameMove),
        if (hasLichess) ...[
          if (hasEval || hasClock)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1),
            ),
          _LichessSection(gameMove: gameMove),
        ],
        if (tags.isNotEmpty) ...[
          if (hasEval || hasClock || hasLichess)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1),
            ),
          MoveTagsView(tags: tags),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _EvalLossLine
// ─────────────────────────────────────────────────────────────────────────────

/// A single line showing the centipawn loss, followed by the evaluation
/// chain that produced it — in parentheses, all values from White's
/// perspective (the app's stored convention).
///
/// - Regular blunder: `Loss: −4.12 ♟  (0.00 ➜ −4.12)`
/// - Missed opportunity: `Loss: −3.00 ♟  (0.00 ➜ 3.00 ➜ 0.00)` — the
///   extra leading value is [GameMove.evalBefore2], the evaluation before
///   the opponent handed over the advantage that then went unclaimed.
///
/// The loss figure is always [GameMove.lossLabel] (which already degrades
/// gracefully to a textual "mate perdido" for mate transitions) — the same
/// formula for both cases, only the parenthetical chain differs in length.
class _EvalLossLine extends StatelessWidget {
  final GameMove gameMove;
  final GameMoveAnnotation? annotation;

  const _EvalLossLine({required this.gameMove, required this.annotation});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isLostOpportunity =
        annotation?.tags.contains(MoveTag.originOpponentErrorMissed) ?? false;

    final chain = gameMove.evalChainLabel(includeBefore2: isLostOpportunity);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text.rich(
        TextSpan(
          style: theme.textTheme.bodyMedium,
          children: [
            TextSpan(
              text: l10n.lossValue(gameMove.lossLabel(l10n)),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.error,
              ),
            ),
            TextSpan(
              text: '  ($chain)',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _ClockLine
// ─────────────────────────────────────────────────────────────────────────────

/// Shows the remaining clock time right after the move, when recorded.
/// Renders nothing when [GameMove.clockAfterLabel] is null.
class _ClockLine extends StatelessWidget {
  final GameMove gameMove;

  const _ClockLine({required this.gameMove});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = gameMove.clockAfterLabel;
    if (label == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Text(
      l10n.timeAfterMove(label),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _LichessSection
// ─────────────────────────────────────────────────────────────────────────────

/// Judgment comment and suggested variation from Lichess.
///
/// Unlike the panel's previous incarnation, this is plain content with no
/// container of its own — it lives inside [BlunderAnalysisPanel]'s single
/// outer box, separated from the eval/clock lines above it by a [Divider].
///
/// The "Ver en Lichess" action is deliberately absent here; it lives in the
/// AppBar via the shared board actions, so it is never duplicated inline.
class _LichessSection extends StatelessWidget {
  final GameMove gameMove;

  const _LichessSection({required this.gameMove});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (gameMove.judgmentComment != null) ...[
          Text(
            l10n.commentLabel,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.secondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            gameMove.judgmentComment!,
            style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurface),
          ),
          if (gameMove.variation != null) const SizedBox(height: 12),
        ],
        if (gameMove.variation != null) ...[
          Text(
            l10n.suggestedVariationLabel,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.secondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            gameMove.variation!,
            style: TextStyle(
              fontSize: 14,
              fontFamily: 'monospace',
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ],
    );
  }
}
