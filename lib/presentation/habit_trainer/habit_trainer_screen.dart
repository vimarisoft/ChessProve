// lib/presentation/habit_trainer/habit_trainer_screen.dart

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/habit_trainer/widgets/habit_trainer_start_view.dart';
import 'package:chess_prove/presentation/shared/widgets/side_picker_widget.dart';
import 'package:chess_prove/presentation/shared/widgets/trainer_error_view.dart';

import 'habit_trainer_notifier.dart';
import 'habit_trainer_state.dart';
import 'widgets/habit_trainer_app_bar.dart';
import 'widgets/habit_trainer_body.dart';

// ── Screen ────────────────────────────────────────────────────────────────────

/// The habit-trainer screen.
///
/// Trains the player on two chess habits that fire on every turn:
///
/// **Habit 1 — anticipate the opponent's threat.**
/// Before the player makes their own move, the board temporarily allows moving
/// the *opponent's* pieces so the player can guess the best enemy reply.  The
/// engine scores the prediction and either auto-advances (good guess) or shows
/// an error banner with action buttons (bad guess).
///
/// **Habit 2 — avoid blunders.**
/// The real position is restored and the player makes their own move.  The
/// engine evaluates the result: if the centipawn loss exceeds the blunder
/// threshold a warning is shown with action buttons; otherwise the session
/// advances automatically.  The opponent (Maia) then replies and the next
/// cycle begins.
///
/// ## Responsibilities of this widget
///
/// This widget is intentionally thin — it only:
///
/// 1. Resolves the starting FEN and watches the [habitTrainerProvider].
/// 2. Routes between three top-level bodies based on the phase:
///    * [SidePickerWidget] for [HabitTrainerPhase.pickingSide].
///    * [TrainerErrorView] for [HabitTrainerPhase.error].
///    * [HabitTrainerBody] for all other active training phases.
/// 3. Renders [HabitTrainerAppBar] which holds the engine toggle and restart
///    action.
///
/// All phase-specific rendering logic lives in [HabitTrainerBody] and the
/// `mapper/` and `widgets/` sub-directories.
class HabitTrainerScreen extends ConsumerWidget {
  /// The FEN position to start training from.
  ///
  /// Defaults to the standard opening position when null.
  final String? initialFen;

  /// The move history leading up to [initialFen], e.g. when launched via
  /// "play habit training from here" on an existing game. Defaults to no
  /// history — a fresh session — when null.
  final List<GameMove>? initialHistory;

  const HabitTrainerScreen({super.key, this.initialFen, this.initialHistory});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final fen = initialFen ?? chess_utils.initialFen;
    final history = IList<GameMove>(initialHistory ?? const []);

    final state = ref.watch(habitTrainerProvider(fen, history));
    final notifier = ref.read(habitTrainerProvider(fen, history).notifier);

    return Scaffold(
      appBar: buildHabitTrainerAppBar(
        ref: ref,
        state: state,
        notifier: notifier,
      ),
      body: switch (state.phase) {
        // Side picker: the player has not yet chosen a color or difficulty.
        HabitTrainerPhase.pickingSide => HabitTrainerStartView(
          fen: fen,
          onStart: notifier.startTraining,
        ),

        // Error: something went wrong — offer a retry.
        HabitTrainerPhase.error => TrainerErrorView(
          message: state.errorMessage ?? l10n.errorUnknown,
          onRetry: notifier.restart,
        ),

        // All active training phases: delegate to the body coordinator.
        _ => HabitTrainerBody(state: state, notifier: notifier),
      },
    );
  }
}
