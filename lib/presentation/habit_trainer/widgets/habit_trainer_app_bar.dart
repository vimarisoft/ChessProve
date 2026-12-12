// lib/presentation/habit_trainer/widgets/habit_trainer_app_bar.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_master_detail_action.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_app_bar.dart';
import 'package:chess_prove/presentation/shared/board/shared_board_actions.dart';

import '../habit_trainer_notifier.dart';
import '../habit_trainer_state.dart';

/// The [AppBar] for the habit-trainer screen.
///
/// Contains two custom actions:
/// * **Restart** — visible once a side has been chosen (i.e. any phase after
///   [HabitTrainerPhase.pickingSide]).  Resets the entire session
/// * **Resign** Ends game and allows engine analysis.

AdaptiveAppBar buildHabitTrainerAppBar({
  required WidgetRef ref,
  required HabitTrainerState state,
  required HabitTrainer notifier,
}) {
  final l10n = AppLocalizations.of(ref.context);
  final game = state.game;
  return AdaptiveAppBar(
    title: l10n.habitTrainerTitle,

    actions: state.phase == HabitTrainerPhase.pickingSide
        ? const []
        : [
            ...buildEngineAction(ref: ref, disabled: game == null, l10n: l10n),
            ...game == null
                ? []
                : buildBoardFlipAction(ref: ref, game: game, l10n: l10n),
            ...[
              AdaptiveMasterDetailAction(
                icon: Icons.refresh,
                label: l10n.actionRestart,
                onTap: (_) => notifier.restart(),
              ),
            ],
            ...[
              AdaptiveMasterDetailAction(
                icon: Icons.flag,
                label: l10n.actionAbandon,
                onTap: (context) => _showAbandonDialog(context, notifier),
              ),
            ],
          ],
  );
}

void _showAbandonDialog(BuildContext context, HabitTrainer notifier) {
  final l10n = AppLocalizations.of(context);
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.abandonGameTitle),
      content: Text(l10n.abandonGameBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l10n.actionCancel),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            notifier.abandonGame();
          },
          child: Text(l10n.actionAbandon),
        ),
      ],
    ),
  );
}
