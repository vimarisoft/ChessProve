// lib/presentation/shared/widgets/engine_panel_widget.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/engine/engine_notifier.dart';
import 'package:chess_prove/presentation/shared/engine/engine_state.dart';

// ── EnginePanelWidget ─────────────────────────────────────────────────────────

/// A self-contained panel that displays Stockfish analysis for a given [fen].
///
/// ## Layout
///
/// The panel has two visual zones:
///
///   ┌──────────────────────────────────────────────────────┐
///   │  🧠  Stockfish                            [chevron]  │  ← header (always visible)
///   ├──────────────────────────────────────────────────────┤
///   │  +0.42  e4 e5 Nf3 …                                  │  ╮
///   │  +0.18  d4 d5 c4 …                                   │  ├ body (collapsed when engine off)
///   │  …                                                   │  ╯
///   └──────────────────────────────────────────────────────┘
///
/// ## Collapsed / expanded = engine off / on
///
/// The chevron in the header **is** the engine toggle: tapping anywhere on the
/// header row calls [engineEnabledProvider.notifier.toggle].  There is no
/// separate Switch widget.  This keeps the collapsed/expanded state perfectly
/// in sync with the global engine-enabled state across all screens — if another
/// screen turns the engine on, this panel opens automatically on the next
/// rebuild.
///
/// ## Theming
///
/// All colors come from the active [ColorScheme], so the panel follows the
/// light/dark theme. The accent (icon, spinner, eval badge) is `primary`.
///
/// ## Width
///
/// The widget expands to fill the horizontal space provided by its parent via
/// `double.infinity`.  No `MediaQuery` call is made, so the panel renders
/// correctly whether it sits in a full-width portrait column or a narrower
/// landscape side-panel.
///
/// ## Reusability
///
/// The panel is screen-agnostic and can be dropped into any layout that
/// provides a bounded-width parent (e.g. `Expanded`, `SizedBox`, `Flexible`).
class EnginePanelWidget extends ConsumerWidget {
  /// The FEN string of the position to analyze.
  final String fen;

  const EnginePanelWidget({required this.fen, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isEnabled = ref.watch(engineEnabledProvider);
    final state = isEnabled
        ? ref.watch(engineProvider(fen))
        : const EngineState();
    final colors = Theme.of(context).colorScheme;

    return Container(
      // Expand to whatever width the parent provides.
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Header ──────────────────────────────────────────────────────────
          // Tapping the header toggles the engine on/off.  The chevron icon
          // rotates 180° when the panel is expanded to indicate the action.
          _EngineHeader(
            isEnabled: isEnabled,
            onTap: () {
              ref.read(engineEnabledProvider.notifier).toggle();
            },
          ),

          // ── Body (shown only when engine is enabled) ─────────────────────
          // AnimatedCrossFade smoothly collapses/expands the analysis section
          // whenever the engine-enabled state changes.
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState: isEnabled
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            // Expanded: shows loading indicator, error, or analysis variants.
            firstChild: _EngineBody(state: state),
            // Collapsed: zero-height placeholder.
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

// ── _EngineHeader ─────────────────────────────────────────────────────────────

/// The always-visible header row of [EnginePanelWidget].
///
/// Displays the engine icon and name on the left, and an animated chevron on
/// the right that reflects the current [isEnabled] state.  Tapping anywhere
/// on the row invokes [onTap] to toggle the engine.
class _EngineHeader extends StatelessWidget {
  final bool isEnabled;
  final VoidCallback onTap;

  const _EngineHeader({required this.isEnabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Engine icon — primary accent, same as the eval badge.
            Icon(Icons.memory, color: colors.primary, size: 20),
            const SizedBox(width: 12),
            // Engine name.
            Expanded(
              child: Text(
                'Stockfish',
                style: TextStyle(
                  color: colors.onSurface,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            // Chevron rotates 180° when the panel is expanded so the arrow
            // always points toward the direction of the toggle action.
            AnimatedRotation(
              turns: isEnabled ? 0.5 : 0.0,
              duration: const Duration(milliseconds: 250),
              child: Icon(
                Icons.expand_more,
                color: colors.onSurfaceVariant,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── _EngineBody ───────────────────────────────────────────────────────────────

/// The collapsible body of [EnginePanelWidget].
///
/// Shows one of three states depending on [EngineState.status]:
///  - [EngineStatus.starting]  → spinner + "Starting…"
///  - [EngineStatus.analyzing] with no variants yet → spinner + "Analyzing..."
///  - [EngineStatus.error]     → error message in red
///  - variants available       → list of [_VariantTile] rows
class _EngineBody extends StatelessWidget {
  final EngineState state;

  const _EngineBody({required this.state});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Starting spinner ───────────────────────────────────────────────
        if (state.status == EngineStatus.starting)
          _StatusRow(label: l10n.engineStarting),

        // ── Analyzing spinner (no variants yet) ───────────────────────────
        if (state.status == EngineStatus.analyzing && state.variants.isEmpty)
          _StatusRow(label: l10n.engineAnalyzing),

        // ── Error message ──────────────────────────────────────────────────
        if (state.status == EngineStatus.error)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(
              state.error ?? l10n.errorUnknown,
              style: TextStyle(color: colors.error, fontSize: 13),
            ),
          ),

        // ── Analysis variants ──────────────────────────────────────────────
        // Each variant is one line: eval badge + SAN move sequence.
        ...state.variants.map((v) => _VariantTile(variant: v)),

        if (state.variants.isNotEmpty) const SizedBox(height: 8),
      ],
    );
  }
}

// ── _StatusRow ────────────────────────────────────────────────────────────────

/// A compact spinner + label row used for "starting" and "analyzing" states.
class _StatusRow extends StatelessWidget {
  final String label;

  const _StatusRow({required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.primary,
            ),
          ),
          SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ── _VariantTile ──────────────────────────────────────────────────────────────

/// One analysis line: a coloured eval badge on the left and the SAN move
/// sequence on the right.
///
/// The eval badge displays centipawn scores as "+0.42" / "−0.18" or a mate
/// announcement as "#3".  Positive values favour White; the sign is always
/// shown for clarity.
///
/// Shows one line only, expandable
// ── _VariantTile (Stateful) ──────────────────────────────────────────────────

class _VariantTile extends StatefulWidget {
  final EngineVariant variant;

  const _VariantTile({required this.variant});

  @override
  State<_VariantTile> createState() => _VariantTileState();
}

class _VariantTileState extends State<_VariantTile>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;

  String get _evalLabel {
    if (widget.variant.whiteMateIn != null) return '#${widget.variant.mateIn}';
    final pawns = widget.variant.whiteCentipawns / 100;
    return pawns >= 0
        ? '+${pawns.toStringAsFixed(2)}'
        : pawns.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Evaluation badge
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 0, horizontal: 6),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  _evalLabel,
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    height:
                        1.0, // reduces the spacing between lines (also affects single-line height)
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Line of moves in SAN
              Expanded(
                child: Text(
                  widget.variant.sanLine,
                  maxLines: _expanded ? null : 1,
                  overflow: _expanded ? null : TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 13,
                    height:
                        1.0, // reduces the spacing between lines (it also affects the height of a single line)
                  ),
                ),
              ),
              // Arrow that rotates when expanded
              AnimatedRotation(
                turns: _expanded ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 250),
                child: Icon(
                  Icons.expand_more,
                  color: colors.onSurfaceVariant,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
