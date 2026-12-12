// presentation/blunder_trainer/blunder_trainer_app_bar_actions.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_board_state.dart';
import 'package:chess_prove/presentation/providers/reviewed_moves_provider.dart';

import '../../data/repositories/database_repository_provider.dart';

import '../shared/adaptive/adaptive_master_detail_action.dart';
import '../shared/board/shared_board_actions.dart';
import 'blunder_trainer_notifier.dart';
import 'blunder_trainer_state.dart';

// ─────────────────────────────────────────────────────────────────────────────
// buildBlunderTrainerAppBarActions
// ─────────────────────────────────────────────────────────────────────────────

/// Builds the list of [AdaptiveMasterDetailAction]s for the AppBar of
/// [BlunderTrainerScreen] during [BlunderTrainerPhase.training].
///
/// ## Action availability by [isAnswered]
///
/// | Action           | Available before answering   | Available after answering    |
/// |------------------|:----------------------------:|:----------------------------:|
/// | Flip board       | ✅                           | ✅                           |
/// | Reviewed         | —                            | ✅ (`position.isError` only) |
/// | Engine           | —                            | ✅                           |
/// | Ver en Lichess   | —                            | ✅                           |
///
/// "Flip board" is available even before the user answers — choosing the
/// board orientation is a viewing preference, not a hint, so there is no
/// reason to withhold it. "Engine" and "Ver en Lichess" remain hidden until
/// [isAnswered] for the reasons described below.
///
/// ## Why Engine / Lichess are gated on [isAnswered]
///
/// Before the user answers, the board is read-only and shows only the
/// orange "user move" arrow — no exploration, no engine. Offering Stockfish
/// at that point would let the user probe the position before committing to
/// an answer, defeating the purpose of the exercise. "Ver en Lichess" is
/// withheld for the same reason: the Lichess game page shows the engine
/// evaluation and annotations for the position.
///
/// Once [isAnswered] is true, [BlunderTrainerNotifier.answer] has already
/// called `unlockNavigator()` on the underlying [blunderBoardProvider], so
/// the board becomes interactive (solved/exploration phases) and these
/// actions become meaningful.
///
/// "Flip board" and "Engine"/"Watch on Lichess" are NOT shown as *disabled*
/// icons before answering — they are simply absent from the list, so
/// [AdaptiveMasterDetailAppBar] does not render placeholders that would hint
/// at their existence.
///
/// ## Parameters
///
/// - [ref]      — [WidgetRef] from the calling build context.
/// - [position] — the [BlunderTrainerPosition] currently shown. Used to
///                determine `game`, `gameMove`, and whether the "Reviewed"
///                action applies.
/// - [isAnswered] — whether the user has already answered the current
///                  position. Gates Engine/Lichess/Reviewed as described above.
List<AdaptiveMasterDetailAction> buildBlunderTrainerAppBarActions({
  required WidgetRef ref,
  required BlunderTrainerPosition position,
  required bool isAnswered,
  required bool atProblem,
  required BlunderTrainerBoardState? blunderTrainerBoardState,
}) {
  final gameMove = position.gameMove;
  final game = gameMove.game;

  final reviewed = ref.watch(isMoveReviewedProvider(gameMove.key));

  final l10n = AppLocalizations.of(ref.context);
  return [
    // ── Reviewed ──────────────────────────────────────────────────────────
    // Only after answering, and only for error positions (blunders / lost
    // opportunities) — non-error positions have no "reviewed" concept.
    if (isAnswered && position.isError)
      AdaptiveMasterDetailAction(
        icon: reviewed ? Icons.task_alt : Icons.radio_button_unchecked,
        label: reviewed ? l10n.unmarkReviewed : l10n.markReviewed,
        onTap: (ctx) async {
          final newReviewed = !reviewed;
          final repo = ref.read(databaseRepositoryProvider);
          await repo.setMoveReviewed(
            gameMove.gameId,
            gameMove.moveNumber,
            gameMove.halfMove,
            newReviewed,
          );

          if (ctx.mounted) {
            ScaffoldMessenger.of(ctx).showSnackBar(
              SnackBar(
                content: Text(
                  newReviewed ? l10n.markedReviewed : l10n.markedUnreviewed,
                ),
              ),
            );
          }
        },
      ),
    // ── See solution ────────────────────────────────────────────────────────
    // Unlocks the move navigator and toggles the solution arrows.
    // Only enabled when the board provider has computed the blunder move.
    ...buildShowBlunderArrowsAction(
      ref: ref,
      enabled: isAnswered && position.isError && atProblem,
      l10n: l10n,
    ),

    // ── Engine / Ver en Lichess ─────────────────────────────────────────────
    // Only after answering — see class doc for rationale. "Flip board" is
    // intentionally excluded here (already added above, available always).

    //       ...isAnswered? buildSharedBoardActions(ref: ref,gameNavigationState: gameNavigationState):[],
    ...buildEngineAction(
      ref: ref,
      disabled: blunderTrainerBoardState == null || !isAnswered,
      l10n: l10n,
    ),
    ...buildBoardFlipAction(ref: ref, game: game, l10n: l10n),
    ...buildLichessAction(ref: ref, gameMove: gameMove, l10n: l10n),
    ...buildTrainHabitsFromHereAction(
      ref: ref,
      gameNavigationState: blunderTrainerBoardState,
      l10n: l10n,
    ),
  ];
}
