// presentation/blunder_review/blunder_single_detail_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/blunder_review/blunder_detail_body.dart';

import '../../../domain/entities/game_move.dart';
import '../shared/adaptive/adaptive_master_detail.dart';
import 'blunder_app_bar_actions.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderSingleDetailScreen
// ─────────────────────────────────────────────────────────────────────────────

/// A standalone blunder detail screen intended for use outside the full
/// blunder review list — for example, when the user taps a blunder row inside
/// a games list screen.
///
/// ## Responsibility
///
/// This screen is intentionally thin: it knows the blunder domain (which
/// actions to show, which wrapper to use) but delegates all layout, AppBar
/// construction, and navigation to [AdaptiveMasterDetail.detailOnly].
/// Callers such as `GamesScreen` do not need to know anything about
/// [BlunderDetailWrapper] or [buildBlunderAppBarActions]
///
/// ## Navigation between siblings
///
/// Pass [siblings] (typically all blunders of the same game) to enable ◀▶
/// navigation in the AppBar.  When [siblings] is empty (the default) the
/// AppBar shows no navigation arrows and the user reviews a single blunder
/// in isolation.
///
/// [initialDetail] must be an element of [siblings] (by identity) for the
/// position indicator and navigation to work correctly.
///
/// ## AppBar actions
///
/// The AppBar shows the same board-related actions as [BlunderReviewScreen]
/// minus the "Filters" action, which is list-specific and has no meaning here.
/// See [buildBlunderAppBarActions] for the full action table.
///
/// ## Example usage from a games screen
///
/// ```dart
/// // Push directly via go_router:
/// context.push(
///   '/blunder-detail',
///   extra: BlunderSingleDetailArgs(
///     initialDetail: tappedBlunder,
///     siblings: game.blunders,   // enables ◀▶ navigation
///   ),
/// );
///
/// // Or instantiate directly in a route builder:
/// GoRoute(
///   path: '/blunder-detail',
///   builder: (ctx, state) {
///     final args = state.extra as BlunderSingleDetailArgs;
///     return BlunderSingleDetailScreen(
///       initialDetail: args.initialDetail,
///       siblings: args.siblings,
///     );
///   },
/// )
/// ```
class BlunderSingleDetailScreen extends StatelessWidget {
  /// The blunder move to display when the screen opens.
  ///
  /// Must be an element of [siblings] (by identity) when [siblings] is
  /// non-empty, so that [AdaptiveMasterDetail.detailOnly] can compute the
  /// correct starting index for navigation.
  final GameMove initialDetail;

  /// All blunders of the same game, used for ◀▶ navigation.
  ///
  /// Defaults to an empty list, which disables navigation arrows and shows
  /// only [initialDetail].
  final List<GameMove> siblings;

  const BlunderSingleDetailScreen({
    super.key,
    required this.initialDetail,
    this.siblings = const [],
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdaptiveMasterDetail.detailOnly<GameMove, GameMove>(
      // ── AppBar ─────────────────────────────────────────────────────────
      appBarTitle: _title(initialDetail, l10n),
      // go_router back button: pop to wherever the caller was.
      appBarLeading: BackButton(onPressed: () => context.pop()),
      // TODO so that the actions can be active and react to what is done in the body
      // we can't pass them already constructed; we have to pass a method that constructs them at the moment
      // of build and that receives
      // the ref as a parameter
      appBarActions: (ref, selected) => buildBlunderAppBarActions(
        ref: ref,

        selectedGameMove: selected,
        // No master list exists in this context — omit the filter action.
        showFilterAction: false,
      ),

      // ── Detail ─────────────────────────────────────────────────────────
      // [BlunderDetailBody] performs the async repository load (game +
      // all moves of the parent game) and renders the body once
      // the data is ready.
      detailBuilder: (ctx, gameMove) => BlunderDetailBody(gameMove: gameMove),

      // ── Navigation ─────────────────────────────────────────────────────
      initialDetail: initialDetail,
      siblings: siblings,
    );
  }

  /// Builds the AppBar title from the blunder move number and color.
  ///
  /// Examples: `'Error — 18. (white)'`, `'Error — 23… (black)'`
  String _title(GameMove gm, AppLocalizations l10n) {
    final color = gm.halfMove == 0 ? l10n.sideWhite : l10n.sideBlack;
    final dot = gm.halfMove == 0 ? '.' : '…';
    return l10n.blunderTitle('${gm.moveNumber}$dot', color);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// BlunderSingleDetailArgs
// ─────────────────────────────────────────────────────────────────────────────

/// Arguments for navigating to [BlunderSingleDetailScreen] via go_router's
/// `extra` parameter.
///
/// ```dart
/// context.push('/blunder-detail', extra: BlunderSingleDetailArgs(
///   initialDetail: blunder,
///   siblings: game.blunders,
/// ));
/// ```
class BlunderSingleDetailArgs {
  final GameMove initialDetail;
  final List<GameMove> siblings;

  const BlunderSingleDetailArgs({
    required this.initialDetail,
    this.siblings = const [],
  });
}
