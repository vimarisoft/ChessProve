// lib/presentation/opening_trainer/opening_trainer_screen.dart

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:chess_prove/domain/entities/opening_position_annotation.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_chess_board_detail_layout.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_master_detail_action.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_app_bar.dart';
import 'package:chess_prove/presentation/shared/board/shared_board_actions.dart';
import 'package:chess_prove/presentation/shared/board/simple_board_providers.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_controller.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_navigator_bar.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';
import 'package:chess_prove/presentation/shared/board/chess_board_widget.dart';
import 'package:chess_prove/presentation/shared/engine/engine_panel_widget.dart';
import 'package:chess_prove/presentation/shared/widgets/feedback_banner_widget.dart';

import 'package:chess_prove/presentation/shared/utils/opening_arrow_shapes.dart';
import 'package:chess_prove/presentation/shared/widgets/opening_stats_table_widget.dart';
import 'package:chess_prove/presentation/shared/widgets/side_picker_widget.dart';
import 'package:chess_prove/presentation/shared/widgets/trainer_error_view.dart';
import 'package:chess_prove/presentation/shared/widgets/trainer_status_row_widget.dart';
import 'package:chess_prove/presentation/theme/app_colors.dart';

import 'opening_trainer_notifier.dart';
import 'opening_trainer_state.dart';

// ── Screen ────────────────────────────────────────────────────────────────────

/// The opening-trainer screen.
///
/// ## Responsive layout
///
/// Portrait/landscape switching and board sizing are delegated to
/// [AdaptiveChessBoardDetailLayout]. [_TrainerSidePanel] is the same
/// two-zone widget in both orientations — status message anchored at the
/// top, scrollable stats+engine panel filling the rest. The move navigator
/// is passed as `boardBottom`, matching the board's own width and deciding
/// its own one-line/two-line arrangement automatically.
///
/// ## Screen-level responsibilities
///
/// - Renders the AppBar with the engine toggle and restart action.
/// - Switches between [SidePickerWidget], [TrainerErrorView], and the main
///   [_ResponsiveTrainerBody] depending on [OpeningTrainerStatus].
/// - Does **not** own any business logic; all state lives in
///   [openingTrainerProvider].
class OpeningTrainerScreen extends ConsumerWidget {
  const OpeningTrainerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(openingTrainerProvider);
    final notifier = ref.read(openingTrainerProvider.notifier);

    final game = state.game;

    return Scaffold(
      appBar: AdaptiveAppBar(
        title: l10n.openingTrainerTitle,

        actions: state.status == OpeningTrainerStatus.pickingSide
            ? const []
            : [
                ...buildEngineAction(
                  ref: ref,
                  disabled: game == null,
                  l10n: l10n,
                ),
                ...buildBoardFlipAction(ref: ref, game: game, l10n: l10n),

                ...buildTrainHabitsFromHereAction(
                  ref: ref,
                  gameNavigationState: state,
                  l10n: l10n,
                ),

                AdaptiveMasterDetailAction(
                  icon: Icons.refresh,
                  label: l10n.actionRestart,
                  onTap: (_) => notifier.restart(),
                ),
              ],
      ),
      body: switch (state.status) {
        OpeningTrainerStatus.pickingSide => SidePickerWidget(
          onPick: (side) => notifier.chooseSide(side, null, null),
        ),
        OpeningTrainerStatus.error => TrainerErrorView(
          message: state.errorMessage ?? l10n.errorUnknown,
          onRetry: notifier.restart,
        ),
        _ => _ResponsiveTrainerBody(state: state, notifier: notifier),
      },
    );
  }
}

// ── Responsive trainer body ───────────────────────────────────────────────────

/// Selects the portrait or landscape layout based on the available dimensions.
///
/// Delegates the portrait/landscape decision and board sizing to
/// [AdaptiveChessBoardDetailLayout]; this widget only builds the board and
/// the shared [_TrainerSidePanel] content.
class _ResponsiveTrainerBody extends ConsumerWidget {
  final OpeningTrainerState state;
  final OpeningTrainer notifier;

  const _ResponsiveTrainerBody({required this.state, required this.notifier});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engineEnabled = ref.watch(engineEnabledProvider);
    final orientation = ref.watch(boardOrientationProvider(state.game));

    // Board params: what to display and whether it currently accepts input.
    // Promotion is resolved internally by chessground before onMove is ever
    // called — this also fixes promotion moves, which this trainer
    // previously could not complete at all.
    final params = notifier.buildBoardWidgetParams();

    final boardWidget = ChessBoardWidget(
      params: params,
      orientation: orientation ? Side.white : Side.black,
      onMove: onMove(notifier),
      shapes: _arrowShapes(state),
    );

    final moveNavigator = state.moves.isNotEmpty
        ? BoardNavigatorBar(
            state: state,
            onGoTo: notifier.goTo,
            layout: BoardNavigatorLayout.auto,
          )
        : null;

    return AdaptiveChessBoardDetailLayout(
      board: boardWidget,
      boardBottom: moveNavigator,
      rightPanel: _TrainerSidePanel(
        state: state,
        notifier: notifier,
        engineEnabled: engineEnabled,
      ),
    );
  }
}

/// Content shown below (portrait) or beside (landscape) the board.
///
/// Stacks the status message, the stats table (feedback and history phases
/// only) and the engine panel. It has no scroll of its own:
/// [AdaptiveChessBoardDetailLayout] scrolls it, so the status banner moves
/// with the rest when the user scrolls down.
class _TrainerSidePanel extends StatelessWidget {
  final OpeningTrainerState state;
  final OpeningTrainer notifier;
  final bool engineEnabled;

  const _TrainerSidePanel({
    required this.state,
    required this.notifier,
    required this.engineEnabled,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStatusWidget(context, state, notifier),
          if (_shouldShowStats(state))
            OpeningStatsTableWidget(
              stats: state.sortedStats,
              isWhiteTurn: state.playerSide == Side.white,
              playedUci: state.playedUci,
              wasCorrect: state.wasCorrect,

              label: l10n.positionStatistics,
            ),
          EnginePanelWidget(fen: state.browseFen),
        ],
      ),
    );
  }

  /// Returns true when the stats table should be shown in Zone 2.
  ///
  /// Stats are relevant after the player has moved (feedback phase) and when
  /// browsing history.  In other phases the table would be empty or misleading.
  bool _shouldShowStats(OpeningTrainerState state) {
    return (state.status == OpeningTrainerStatus.showingFeedback ||
            state.status == OpeningTrainerStatus.browsingHistory) &&
        state.stats.isNotEmpty;
  }
}

// ── Status widget builder ─────────────────────────────────────────────────────

/// Builds the appropriate status widget for [state] in both portrait and
/// landscape layouts.
///
/// Extracted as a top-level function so it can be called from both
/// [_TrainerSidePanel] (Zone 1), for both portrait and landscape,
/// without duplicating the switch logic.
Widget _buildStatusWidget(
  BuildContext context,
  OpeningTrainerState state,
  OpeningTrainer notifier,
) {
  final l10n = AppLocalizations.of(context);
  final width = MediaQuery.of(context).size.width;

  return switch (state.status) {
    OpeningTrainerStatus.waitingForPlayerMove => _TurnMessage(
      playerSide: state.playerSide,
      opponentMoveStats: state.opponentMoveStats,
    ),
    OpeningTrainerStatus.loadingStats ||
    OpeningTrainerStatus.opponentThinking => TrainerStatusRowWidget(
      label: state.status == OpeningTrainerStatus.loadingStats
          ? l10n.loadingStatistics
          : l10n.opponentThinking,
    ),
    OpeningTrainerStatus.noStats => _NoStatsCard(
      onMenu: notifier.restart,
      onPlayFromHere: () => context.push(
        '/habit-trainer',
        extra: {
          'fen': state.browseFen,
          'history': state.moves,
        }, // List<GameMove>
      ),
    ),
    OpeningTrainerStatus.showingFeedback =>
      state.playedStat == null
          ? FeedbackBannerWidget(
              color: context.appColors.warning,
              icon: Icons.check_circle_outline,
              title: l10n.noLichessStatsForMove,
              subtitle: '',
              width: width * 0.9,
              onRetry: notifier.retryMove,
              onSecondAction: notifier.letOpponentMove,
              secondActionLabel: l10n.moveOpponent,
              secondActionIcon: Icons.arrow_forward,
            )
          : FeedbackBannerWidget(
              color: (state.wasBest ?? false)
                  ? context.appColors.success
                  : (state.wasCorrect ?? false)
                  ? context.appColors.warning
                  : context.appColors.blunder,
              icon: ((state.wasCorrect ?? false) || (state.wasBest ?? false))
                  ? Icons.check_circle_outline
                  : Icons.cancel_outlined,
              title: ((state.wasCorrect ?? false) || (state.wasBest ?? false))
                  ? l10n.success
                  : l10n.notTheBestMove,
              subtitle: _buildFeedbackMessage(
                state.playedStat,
                state.wasCorrect,
                state.wasBest,
                state.bestMoveUci,
                l10n,
              ),
              width: width * 0.9,
              onRetry: notifier.retryMove,
              onSecondAction: notifier.letOpponentMove,
              secondActionLabel: l10n.moveOpponent,
              secondActionIcon: Icons.arrow_forward,
            ),
    OpeningTrainerStatus.browsingHistory =>
      state.stats.isEmpty
          ? const SizedBox.shrink()
          // In landscape the stats table lives in Zone 2, so the status zone
          // shows the personal annotation record only (no table duplication).
          : state.annotation != null
          ? _PersonalRecord(annotation: state.annotation!)
          : const SizedBox.shrink(),
    _ => const SizedBox.shrink(),
  };
}

/// Builds the subtitle message for the feedback banner.
///
/// Combines the opponent-move information from [opponentMoveStats] with a
/// qualitative assessment based on [wasCorrect].
String _buildFeedbackMessage(
  OpeningMoveStat? opponentMoveStats,
  bool? wasCorrect,
  bool? wasBest,
  String? bestMoveUci,
  AppLocalizations l10n,
) {
  if (opponentMoveStats == null) {
    return l10n.noLichessStatsForYourMove;
  }
  final assessment = (wasBest ?? false)
      ? l10n.playedMostWinningLine
      : (wasCorrect ?? false)
      ? l10n.playedGoodWinRateLine
      : l10n.playedNotTopWinning;

  return '${opponentMoveStats.moveInfoMessage}  $assessment';
}

// ── Helper widgets ────────────────────────────────────────────────────────────

/// Styled card shown when it is the player's turn to move.
///
/// Displays the player's piece color (king icon), the last opponent-move
/// information from [opponentMoveStats] when available, and the "your turn"
/// prompt.
class _TurnMessage extends StatelessWidget {
  final Side? playerSide;
  final OpeningMoveStat? opponentMoveStats;

  const _TurnMessage({
    required this.playerSide,
    required this.opponentMoveStats,
  });

  @override
  Widget build(BuildContext context) {
    final icon = playerSide == Side.white ? '♔' : '♚';
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Container(
      // Fill the available width so the card respects the parent's constraints
      // in both portrait (full width) and landscape (right column width).
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            icon,
            style: TextStyle(
              fontSize: 24,
              color: colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _buildMessage(opponentMoveStats, l10n),
              style: TextStyle(
                color: colorScheme.primary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the turn message, optionally prefixed with the last opponent-move
  /// statistics when [opponentMoveStats] is available.
  String _buildMessage(
    OpeningMoveStat? opponentMoveStats,
    AppLocalizations l10n,
  ) {
    final prompt = l10n.yourTurn;
    if (opponentMoveStats == null) return prompt;
    return '${opponentMoveStats.moveInfoMessage}  $prompt';
  }
}

/// Shown when Lichess has no explorer data for the current position.
///
/// Offers two escape routes: restart the session (menu) or continue playing
/// from the current position in the habit trainer.
class _NoStatsCard extends StatelessWidget {
  final VoidCallback onMenu;
  final VoidCallback onPlayFromHere;

  const _NoStatsCard({required this.onMenu, required this.onPlayFromHere});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(
            Icons.explore_off,
            color: colorScheme.onSurface.withValues(alpha: 0.4),
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            l10n.noLichessDataForPosition,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurface.withValues(alpha: 0.7),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.endOfOpeningTree,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurface.withValues(alpha: 0.4),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.home_outlined),
                label: Text(l10n.backToMenu),
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                ),
                onPressed: onMenu,
              ),
              const SizedBox(width: 16),
              TextButton.icon(
                icon: const Icon(Icons.play_arrow_outlined),
                label: Text(l10n.playFromHere),
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                ),
                onPressed: onPlayFromHere,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Displays the player's historical performance for the current position.
///
/// Shows how many times the position has been seen and the percentage of
/// correct moves made in previous sessions.
class _PersonalRecord extends StatelessWidget {
  final OpeningPositionAnnotation annotation;

  const _PersonalRecord({required this.annotation});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final pct = annotation.correctPct;
    final pctStr = pct == null ? '—' : '${(pct * 100).toStringAsFixed(0)}%';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            Icons.person_outline,
            color: colorScheme.onSurface.withValues(alpha: 0.4),
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            l10n.openingHistory(
              annotation.timesSeen,
              pctStr,
              annotation.timesCorrect,
            ),
            style: TextStyle(
              color: colorScheme.onSurface.withValues(alpha: 0.55),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Arrow shapes ──────────────────────────────────────────────────────────────

/// Builds the [Shape] set for the board based on the current trainer state.
///
/// Arrows are shown only during [OpeningTrainerStatus.showingFeedback] and
/// [OpeningTrainerStatus.browsingHistory] so the board is not cluttered while
/// the player is thinking.
ISet<Shape> _arrowShapes(OpeningTrainerState state) {
  final showArrows =
      state.status == OpeningTrainerStatus.showingFeedback ||
      state.status == OpeningTrainerStatus.browsingHistory;

  if (!showArrows) return ISet();
  if (state.stats.isEmpty || state.playerSide == null) return ISet();

  return buildOpeningArrowShapes(
    stats: state.stats,
    isWhiteTurn: state.playerSide == Side.white,
    playedUci: state.playedUci,
  );
}
