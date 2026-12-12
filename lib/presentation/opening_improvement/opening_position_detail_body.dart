// presentation/opening_improvement/opening_position_detail_body.dart

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/domain/entities/opening_improvement_move.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_position_detail_notifier.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_position_detail_state.dart'
    show OpeningPositionDetailStatus, OpeningPositionDetailState;

import 'package:chess_prove/presentation/shared/adaptive/adaptive_chess_board_detail_layout.dart';
import 'package:chess_prove/presentation/shared/board/simple_board_providers.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_controller.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_navigator_bar.dart';

import 'package:chess_prove/presentation/shared/utils/opening_arrow_shapes.dart';
import 'package:chess_prove/presentation/shared/board/chess_board_widget.dart';
import 'package:chess_prove/presentation/shared/engine/engine_panel_widget.dart';
import 'package:chess_prove/presentation/shared/widgets/game_info/game_info_header.dart';

import 'package:chess_prove/presentation/shared/widgets/opening_stats_table_widget.dart';

// ── Public entry-point ────────────────────────────────────────────────────────

/// The full detail content for a single [OpeningImprovementMove], without any
/// [Scaffold] wrapper.
///
/// This widget can be embedded in two different contexts:
///
/// - **Tablet**: rendered inline inside the detail panel of
///   [AdaptiveMasterDetail], next to the improvement list.
/// - **Phone**: hosted inside the [_PhoneDetailScreen] pushed by
///   [AdaptiveMasterDetail], which provides the [Scaffold] and [AppBar].
///
/// ## Layout variants
///
/// The widget uses [LayoutBuilder] to react to its own available width, not
/// to the full screen width.  This makes it correct regardless of how much
/// space [AdaptiveMasterDetail] assigns to the detail panel.
///
/// ### Single-column (width < [_kTwoColumnThreshold]) — phone default
///
/// ```
/// ┌──────────────────────────────┐
/// │  [_ExplorationReturnChip]    │  (only during exploration)
/// │  ChessBoardWidget            │  (fills full width → square)
/// │  OpeningStatsTableWidget     │  (scrolls with the rest)
/// │  EnginePanelWidget           │
/// ├──────────────────────────────┤
/// │  _GameSelector               │  (only when > 1 game)
/// │  _NavigationBar (fixed)      │  ⏮ ◀ ⊙ ▶ ⏭
/// └──────────────────────────────┘
/// ```
///
/// ### Two-column (width ≥ [_kTwoColumnThreshold]) — tablet panel
///
/// ```
/// ┌──────────────────┬───────────────────────┐
/// │ [chip]           │  OpeningStatsTable    │
/// │ ChessBoardWidget │  (Expanded flex:2,    │
/// │ (fixed square,   │   independent scroll) │
/// │  height=width)   ├───────────────────────┤
/// │                  │  EnginePanelWidget    │
/// │                  │  (Expanded flex:1,    │
/// │                  │   independent scroll) │
/// ├──────────────────┴───────────────────────┤
/// │  _GameSelector   (only when > 1 game)   │
/// │  _NavigationBar (fixed, full width)      │
/// └──────────────────────────────────────────┘
/// ```
///
/// The board is sized as a perfect square whose side equals the left column
/// width, guaranteeing the full board is always visible without scrolling.
/// The right column splits its available height between stats (flex 2) and
/// engine (flex 1), each with its own independent scroll.
///
/// ## Game selector
///
/// When the same opening position appears in more than one of the user's
/// games, a [_GameSelector] row is shown above [_NavigationBar] in both
/// layout variants.  It displays the current game index and total game count
/// (e.g. "2/5") with ◀ ▶ buttons to cycle through games.
class OpeningPositionDetailBody extends ConsumerWidget {
  /// The opening position whose detail is being displayed.
  final OpeningImprovementMove move;

  const OpeningPositionDetailBody({super.key, required this.move});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(openingPositionDetailProvider(move));
    final notifier = ref.read(openingPositionDetailProvider(move).notifier);

    return switch (state.status) {
      OpeningPositionDetailStatus.loading => const Center(
        child: CircularProgressIndicator(),
      ),
      OpeningPositionDetailStatus.error => Center(
        child: Text(state.errorMessage ?? l10n.errorGeneric),
      ),
      OpeningPositionDetailStatus.ready => _ReadyBody(
        ref: ref,
        state: state,
        notifier: notifier,
        move: move,
      ),
    };
  }
}

// ── Ready body ────────────────────────────────────────────────────────────────

/// Rendered when [OpeningPositionDetailStatus.ready].
///
/// Prepares the shared data (shapes, gameData) once and delegates to either
/// [_SingleColumnLayout] or [_TwoColumnLayout] depending on the available
/// width reported by [LayoutBuilder].
class _ReadyBody extends StatelessWidget {
  final WidgetRef ref;
  final OpeningPositionDetailState state;
  final OpeningPositionDetailNotifier notifier;
  final OpeningImprovementMove move;

  const _ReadyBody({
    required this.ref,
    required this.state,
    required this.notifier,
    required this.move,
  });

  @override
  Widget build(BuildContext context) {
    // ── playedUci ─────────────────────────────────────────────────────────────
    //
    // At the target position: the user's game move → rendered as a blue arrow.
    // While browsing: resolved from stats by SAN match.
    // While exploring a free branch: null (no "game move" concept).
    final playedUci = state.atTarget ? move.playedUci : state.playedUciAtBrowse;

    // ── Arrow shapes ──────────────────────────────────────────────────────────
    //
    // Proportional arrows built from opening explorer stats.  Each move gets
    // an arrow whose thickness is proportional to its play frequency.
    final arrowShapes = state.hasStats
        ? buildOpeningArrowShapes(
            stats: state.openingStats,
            isWhiteTurn: state.isWhiteTurnAtBrowse,
            playedUci: playedUci,
          )
        : ISet<Shape>();

    final allShapes = ISet<Shape>({...arrowShapes});

    // ── Stats table widget (shared between both layouts) ──────────────────────
    final statsWidget = state.hasStats
        ? OpeningStatsTableWidget(
            stats: state.openingStats,
            isWhiteTurn: state.isWhiteTurnAtBrowse,
            playedUci: playedUci,
            ecoSuperGroupName: state.atTarget ? move.ecoSuperGroupName : null,
            ecoGroupName: state.atTarget ? move.ecoGroupName : null,
            displayEco: state.atTarget ? move.displayEco : null,
            displayName: state.atTarget ? move.displayName : null,
          )
        : null;
    final boardOrientation = ref.watch(
      boardOrientationProvider(state.currentGame),
    );
    // ── Board widget (shared between both layouts) ────────────────────────────
    //
    // The board is always interactive; the user can explore any continuation
    // regardless of which side they played in the original game. Promotion
    // is resolved internally by chessground before onExplorationMove is
    // ever called.
    final boardWidget = ChessBoardWidget(
      params: notifier.buildBoardWidgetParams(),
      orientation: boardOrientation ? Side.white : Side.black,
      shapes: allShapes.isEmpty ? null : allShapes,
      onMove: onMove(notifier),
    );

    final rightPanel = Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        children: [
          ?statsWidget,
          const Divider(height: 16, thickness: 1),
          EnginePanelWidget(fen: state.browseFen),
        ],
      ),
    );

    // Fixed bar at the bottom: game selector only (hidden with a single game).
    final bottomBar = Column(
      children: [
        const Divider(height: 1, thickness: 1),
        _GameSelector(state: state, notifier: notifier),
      ],
    );

    return AdaptiveChessBoardDetailLayout(
      boardTop: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GameInfoHeader(game: state.currentGame, showOpening: false),
          if (state.isExploring)
            _ExplorationReturnChip(onReturn: notifier.exitExploration),
        ],
      ),
      board: boardWidget,
      boardBottom: BoardNavigatorBar.explorable(
        state: state,
        onGoTo: notifier.goTo,
        layout: BoardNavigatorLayout.auto,
      ),
      rightPanel: rightPanel,
      bottomBar: bottomBar,
      breakpoint: 460.0,
      boardWidthFraction: 0.45,
    );
  }
}

// ── Game selector ─────────────────────────────────────────────────────────────

/// Previous / next game controls shown when the same opening position
/// appears in more than one of the user's games.
///
/// Displays "current / total" (e.g. "2/5") and ◀ ▶ buttons to cycle through
/// games.  Renders as [SizedBox.shrink] when only zero or one game is
/// available, so it is always safe to include unconditionally in the layout.
class _GameSelector extends StatelessWidget {
  final OpeningPositionDetailState state;
  final OpeningPositionDetailNotifier notifier;

  const _GameSelector({required this.state, required this.notifier});

  @override
  Widget build(BuildContext context) {
    // Hide entirely when there is only one game (or none): showing "1/1" with
    // both navigation buttons disabled adds visual noise without value.
    if (state.availableGames.length <= 1) return const SizedBox.shrink();

    final current = state.currentGameIndex + 1;
    final total = state.availableGames.length;

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: state.hasPreviousGame ? notifier.previousGame : null,
        ),
        Text('$current/$total', style: const TextStyle(fontSize: 14)),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: state.hasNextGame ? notifier.nextGame : null,
        ),
      ],
    );
  }
}

// ── Exploration return chip ───────────────────────────────────────────────────

/// Shown above the board when the user is exploring a free branch.
///
/// Tapping it calls [notifier.exitExploration], which discards the free-play
/// moves and returns the board to the target position.
class _ExplorationReturnChip extends StatelessWidget {
  final VoidCallback onReturn;
  const _ExplorationReturnChip({required this.onReturn});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ActionChip(
        avatar: const Icon(Icons.undo, size: 16),
        label: Text(l10n.backToGame),
        onPressed: onReturn,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
