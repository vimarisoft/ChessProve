// presentation/opening_improvement/opening_improvement_single_detail_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/extensions/opening_improvement_move_extensions.dart';

import '../../domain/entities/opening_improvement_move.dart';
import '../shared/adaptive/adaptive_master_detail.dart';
import '../shared/board/shared_board_actions.dart';
import 'opening_position_detail_body.dart';

// ─────────────────────────────────────────────────────────────────────────────
// OpeningImprovementSingleDetailScreen
// ─────────────────────────────────────────────────────────────────────────────

/// A standalone opening improvement detail screen for use outside the full
/// improvement list — specifically when the user taps an improvement row
/// inside [GamesScreen].
///
/// ## Responsibility
///
/// This screen is intentionally thin: it knows the opening-improvement domain
/// (which body and actions to use) but delegates all layout, AppBar
/// construction, and navigation to [AdaptiveMasterDetail.detailOnly].
/// Callers such as [GamesScreen] do not need to know anything about
/// [OpeningPositionDetailBody] or [buildOpeningImprovementAppBarActions].
///
/// ## Navigation between siblings
///
/// Pass [siblings] (all improvements of the same game) to enable ◀▶
/// navigation in the AppBar. When [siblings] is empty (the default) the
/// AppBar shows no navigation arrows and the user reviews a single position
/// in isolation.
///
/// [initialDetail] must be an element of [siblings] (by identity) for the
/// position indicator and navigation to work correctly.
///
/// ## AppBar actions
///
/// The AppBar shows the same board-related actions as [OpeningImprovementScreen]
/// minus the "Filters" action, which is list-specific and has no meaning here.
/// See [buildOpeningImprovementAppBarActions] for the full action table.
class OpeningImprovementSingleDetailScreen extends StatelessWidget {
  /// The improvement position to display when the screen opens.
  ///
  /// Must be an element of [siblings] (by identity) when [siblings] is
  /// non-empty, so that [AdaptiveMasterDetail.detailOnly] can compute the
  /// correct starting index for navigation.
  final OpeningImprovementMove initialDetail;

  /// All improvements of the same game, used for ◀▶ navigation.
  ///
  /// Defaults to an empty list, which disables navigation arrows and shows
  /// only [initialDetail].
  final List<OpeningImprovementMove> siblings;

  const OpeningImprovementSingleDetailScreen({
    super.key,
    required this.initialDetail,
    this.siblings = const [],
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdaptiveMasterDetail.detailOnly<
      OpeningImprovementMove,
      OpeningImprovementMove
    >(
      // ── AppBar ────────────────────────────────────────────────────────────
      appBarTitle: _title(initialDetail, l10n),
      appBarLeading: BackButton(onPressed: () => context.pop()),
      appBarActions: (ref, selected) => buildOpeningImprovementAppBarActions(
        ref: ref,
        move: selected,
        l10n: l10n,
      ),

      // ── Detail ────────────────────────────────────────────────────────────
      detailBuilder: (_, move) => OpeningPositionDetailBody(move: move),

      // ── Navigation ────────────────────────────────────────────────────────
      initialDetail: initialDetail,
      siblings: siblings,
    );
  }

  /// Builds the AppBar title from the move notation and user color.
  ///
  /// Examples: `'Opening — 5. (white)'`, `'Opening — 8… (black)'`
  String _title(OpeningImprovementMove move, AppLocalizations l10n) {
    final color = move.userIsWhite ? l10n.sideWhite : l10n.sideBlack;
    return l10n.openingMoveTitle(move.fullMoveNotation, color);
  }
}
