// presentation/shared/board/shared_board_actions.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:chess_prove/domain/entities/opening_improvement_move.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/blunder_review/blunder_arrows_visibility.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_position_detail_notifier.dart';
import 'package:chess_prove/presentation/shared/board_navigation/game_navigation_state.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../domain/entities/game.dart';
import '../../../domain/entities/game_move.dart';
import '../adaptive/adaptive_master_detail_action.dart';
import 'simple_board_providers.dart';
import '../engine/engine_enabled_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// buildBoardFlipAction
// ─────────────────────────────────────────────────────────────────────────────

/// Builds the single "Flip board" [AdaptiveMasterDetailAction].
///
/// Toggles [boardOrientationProvider] for [game]. Disabled (returns an action
/// with `onTap: null`) until [game] is known, since board orientation is keyed
/// on the [Game] entity.
///
/// Split out from [buildSharedBoardActions] so callers that want to offer
/// board flipping independently of engine/Lichess access — e.g. the blunder
/// trainer, which allows flipping before the user answers but withholds the
/// engine and Lichess link until afterwards — can do so without duplicating
/// the orientation-toggle logic.
///
/// Returns a single-element list (rather than a bare action) so callers can
/// splice it into an action list with the spread operator, consistent with
/// [buildEngineAndLichessActions] and [buildSharedBoardActions].
List<AdaptiveMasterDetailAction> buildBoardFlipAction({
  required WidgetRef ref,
  required Game? game,
  required AppLocalizations l10n,
}) {
  // Watching here (even though the icon itself is static) keeps this
  // function's reactive contract consistent with the other builders: any
  // future visual state tied to orientation can be added without changing
  // call sites.
  if (game != null) {
    ref.watch(boardOrientationProvider(game));
  }

  return [
    AdaptiveMasterDetailAction(
      icon: Icons.screen_rotation_alt,
      label: l10n.flipBoard,
      onTap: game == null
          ? null
          : (_) => ref.read(boardOrientationProvider(game).notifier).toggle(),
    ),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// buildShowBlunderArrowsAction
// ─────────────────────────────────────────────────────────────────────────────

/// Builds the single show blunder arrows  [AdaptiveMasterDetailAction].
///

List<AdaptiveMasterDetailAction> buildShowBlunderArrowsAction({
  required WidgetRef ref,
  required bool enabled,
  required AppLocalizations l10n,
}) {
  // Watching here (even though the icon itself is static) keeps this
  // function's reactive contract consistent with the other builders: any
  // future visual state tied to orientation can be added without changing
  // call sites.
  final showArrow = ref.watch(blunderArrowsVisibilityProvider);

  return [
    // ── Show solution ────────────────────────────────────────────────────────
    // Unlocks the move navigator and toggles the solution arrows.
    // Only enabled when the board provider has computed the blunder move.
    AdaptiveMasterDetailAction(
      icon: showArrow ? Icons.visibility : Icons.visibility_off,
      label: showArrow ? l10n.hideSolution : l10n.showSolution,
      onTap: !enabled
          ? null
          : (_) {
              ref.read(blunderArrowsVisibilityProvider.notifier).toggle();
            },
    ),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// buildEngineAction
// ─────────────────────────────────────────────────────────────────────────────

/// Builds the "Motor" [AdaptiveMasterDetailAction]s.
///
/// - **Motor** — toggles the global [engineEnabledProvider]. Always enabled.
List<AdaptiveMasterDetailAction> buildEngineAction({
  required WidgetRef ref,
  required bool disabled,
  required AppLocalizations l10n,
}) {
  final engineEnabled = ref.watch(engineEnabledProvider);

  return [
    // ── Motor ──────────────────────────────────────────────────────────────
    AdaptiveMasterDetailAction(
      icon: engineEnabled ? Icons.psychology : Icons.psychology_alt,
      label: engineEnabled ? l10n.disableEngine : l10n.enableEngine,
      onTap: disabled
          ? null
          : (_) => ref.read(engineEnabledProvider.notifier).toggle(),
    ),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// buildLichessAction
// ─────────────────────────────────────────────────────────────────────────────

/// Builds the  "View on Lichess" [AdaptiveMasterDetailAction]s.
///
/// - **View on Lichess** — opens [gameMove] in the device browser at the exact
///   ply. Disabled until [gameMove] is known.

List<AdaptiveMasterDetailAction> buildLichessAction({
  required WidgetRef ref,
  required GameMove? gameMove,
  required AppLocalizations l10n,
}) {
  return [
    AdaptiveMasterDetailAction(
      icon: Icons.open_in_browser,
      label: l10n.viewOnLichess,
      onTap: gameMove == null || gameMove.isExplorationMove
          ? null
          : (ctx) => openGameMoveInLichess(ctx, gameMove),
    ),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// buildSharedBoardActions
// ─────────────────────────────────────────────────────────────────────────────

/// Builds the three [AdaptiveMasterDetailAction]s common to every screen that
/// displays a navigable (uses interactive chess board with Stockfish support, in the order
/// `[Engine, Flip board, Show on Lichess]`.
///
/// This is a thin convenience wrapper combining [buildEngineAndLichessActions]
/// , [buildBoardFlipAction]  for callers that always want all three together
/// — currently `buildBlunderAppBarActions` (blunder review screen), where
/// these actions are always shown as a group regardless of any "answered"
/// state.
///
/// Callers that need to show a subset under different conditions (e.g. the
/// blunder trainer, which shows "Flip board" before answering but "Motor"
/// / "Ver en Lichess" only afterwards) should call [buildBoardFlipAction] and
/// [buildEngineAndLichessActions] directly instead.
///
/// ## Enabling / disabling actions
///
/// - [game] and [gameMove] may be null when no detail is currently active
///   (e.g. tablet master-detail with nothing selected). When null, the
///   corresponding action's `onTap` is null, which
///   [AdaptiveMasterDetailAppBar] renders as disabled.
List<AdaptiveMasterDetailAction> buildSharedBoardActions({
  required WidgetRef ref,

  required GameNavigationState? gameNavigationState,
  required AppLocalizations l10n,
}) {
  final gameMove = gameNavigationState?.currentGameMove;
  final game = gameNavigationState?.navigatorMoves.firstOrNull?.game;

  // Preserve the original [Motor, Flip board, Ver en Lichess] order.
  return [
    ...buildEngineAction(
      ref: ref,
      disabled: gameNavigationState == null,
      l10n: l10n,
    ),
    ...game == null
        ? []
        : buildBoardFlipAction(ref: ref, game: game, l10n: l10n),
    ...buildLichessAction(ref: ref, gameMove: gameMove, l10n: l10n),
    ...gameNavigationState == null
        ? []
        : buildTrainHabitsFromHereAction(
            ref: ref,
            gameNavigationState: gameNavigationState,
            l10n: l10n,
          ),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// buildTrainHabitsFromHereAction
// ─────────────────────────────────────────────────────────────────────────────

/// Builds the single "Train from here" [AdaptiveMasterDetailAction].
///
/// Navigates to the habit trainer starting at [fen], carrying [history] as
/// the session's starting move list so the trainer's move navigator shows
/// the moves already played instead of starting from scratch. Disabled
/// (returns an action with `onTap: null`) until [fen] is known — e.g. no
/// position is selected yet in a tablet master-detail layout.
///
/// [history] defaults to an empty list when null, which starts a fresh
/// session with no prior moves — the same as opening the habit trainer
/// without any FEN at all. Callers that have no notion of game history
/// (e.g. opening-improvement screens) can pass null for it.
///
/// Kept separate from [buildSharedBoardActions] so callers decide where in
/// their action list this belongs, the same way [buildBoardFlipAction] and
/// [buildShowBlunderArrowsAction] are offered independently.
List<AdaptiveMasterDetailAction> buildTrainHabitsFromHereAction({
  required WidgetRef ref,
  required GameNavigationState? gameNavigationState,
  required AppLocalizations l10n,
}) {
  final fen = gameNavigationState?.browseFen;
  // Only the moves up to the browsed position belong to the training
  // session; moves played after it in the source game must not leak in.
  final history = gameNavigationState?.navigatorMoves.sublist(
    0,
    gameNavigationState.browseIndex + 1,
  );
  return [
    AdaptiveMasterDetailAction(
      icon: Icons.model_training,
      label: l10n.trainFromHere,
      onTap: gameNavigationState == null
          ? null
          : (ctx) => ctx.push(
              '/habit-trainer',
              extra: {'fen': fen, 'history': history},
            ),
    ),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// openGameMoveInLichess
// ─────────────────────────────────────────────────────────────────────────────

/// Opens [gameMove] in Lichess at the exact ply in the device browser.
///
/// URL format: `https://lichess.org/{gameId}?{color}#{ply}`, where
/// `ply = (moveNumber − 1) × 2 + halfMove + 1` and `color` is the side to
/// orient the board toward (the side that played [gameMove]).
///
/// Shows a [SnackBar] if the URL could not be launched (e.g. no browser
/// available).
///
/// Exposed as a top-level function (rather than nested inside
/// [buildSharedBoardActions]) so it can also be called directly from
/// in-board widgets such as `_AnalysisPanel`, which offer their own
/// "Ver en Lichess" button independent of the AppBar action.
Future<void> openGameMoveInLichess(
  BuildContext context,
  GameMove gameMove,
) async {
  final l10n = AppLocalizations.of(context);
  final ply = (gameMove.moveNumber - 1) * 2 + gameMove.halfMove + 1;
  final color = gameMove.halfMove == 0 ? 'white' : 'black';
  final uri = Uri.parse('https://lichess.org/${gameMove.gameId}?$color#$ply');
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.couldNotOpenLichess)));
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// openFenInLichess
// ─────────────────────────────────────────────────────────────────────────────

/// Opens a position given by FEN in the Lichess Analysis Board in the device
/// browser, oriented toward [userIsWhite].
///
/// URL format: `https://lichess.org/analysis/{fenUrl}?color={color}`, where
/// spaces in the FEN are replaced with underscores as required by the Lichess
/// URL schema.
///
/// Shows a [SnackBar] if the URL could not be launched (e.g. no browser
/// available).
///
/// Used by [buildOpeningImprovementAppBarActions] and
/// [OpeningImprovementSingleDetailScreen] to open an opening position from
/// an [OpeningImprovementMove], where there is no game ID or ply — only a FEN.
Future<void> openFenInLichess(
  BuildContext context,
  String fen,
  bool userIsWhite,
) async {
  final l10n = AppLocalizations.of(context);
  final color = userIsWhite ? 'white' : 'black';
  final fenUrl = fen.replaceAll(' ', '_');
  final uri = Uri.parse('https://lichess.org/analysis/$fenUrl?color=$color');
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.couldNotOpenLichess)));
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// buildOpeningImprovementAppBarActions
// ─────────────────────────────────────────────────────────────────────────────

/// Builds the "Motor" and "Ver en Lichess" [AdaptiveMasterDetailAction]s for
/// any screen that displays an [OpeningImprovementMove] detail.
///
/// - **Motor** — toggles the global [engineEnabledProvider]. Disabled when
///   [move] is null (no position selected).
/// - **Ver en Lichess** — opens the position FEN in the Lichess Analysis Board
///   via [openFenInLichess]. Disabled when [move] is null.
///
/// Used both by [OpeningImprovementScreen] (master-detail, where [move] is
/// the currently selected item or null) and by
/// [OpeningImprovementSingleDetailScreen] (detail-only, where [move] is
/// always non-null).
List<AdaptiveMasterDetailAction> buildOpeningImprovementAppBarActions({
  required WidgetRef ref,
  required OpeningImprovementMove? move,
  required AppLocalizations l10n,
}) {
  final detailState = move == null
      ? null
      : ref.watch(openingPositionDetailProvider(move));

  return buildSharedBoardActions(
    ref: ref,
    gameNavigationState: detailState,
    l10n: l10n,
  );
}
