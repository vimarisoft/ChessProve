// lib/presentation/habit_trainer/widgets/habit_trainer_body.dart

import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_chess_board_detail_layout.dart';
import 'package:chess_prove/presentation/shared/board/simple_board_providers.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_controller.dart';
import 'package:chess_prove/presentation/shared/board_navigation/board_navigator_bar.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/board/chess_board_widget.dart';
import 'package:chess_prove/presentation/shared/engine/engine_panel_widget.dart';

import 'package:chess_prove/presentation/shared/widgets/trainer_message_panel.dart';

import '../mappers/trainer_arrow_mapper.dart';
import '../mappers/trainer_message_mapper.dart';
import '../habit_trainer_notifier.dart';
import '../habit_trainer_state.dart';
import 'habit_trainer_action_bar.dart';

/// The main content area for all active training phases.
///
/// Portrait/landscape switching and board sizing are delegated to
/// [AdaptiveChessBoardDetailLayout]. The right-side content (messages,
/// action bar, engine panel, move navigator) is the same widget in both
/// orientations — it just scrolls independently of the board.
class HabitTrainerBody extends StatefulWidget {
  final HabitTrainerState state;
  final HabitTrainer notifier;

  const HabitTrainerBody({
    super.key,
    required this.state,
    required this.notifier,
  });

  @override
  State<HabitTrainerBody> createState() => _HabitTrainerBodyState();
}

class _HabitTrainerBodyState extends State<HabitTrainerBody> {
  /// Whether the engine arrow overlay is currently visible.
  ///
  /// Toggled by the "Show" button in [HabitTrainerActionBar]. Automatically
  /// reset to false when the session leaves a feedback phase.
  bool _showArrows = false;

  @override
  void didUpdateWidget(HabitTrainerBody oldWidget) {
    super.didUpdateWidget(oldWidget);

    const feedbackPhases = {
      HabitTrainerPhase.habit12ShowingOpponentFeedback,
      HabitTrainerPhase.habit22ShowingBlunderWarning,
    };

    final wasInFeedback = feedbackPhases.contains(oldWidget.state.phase);
    final nowInFeedback = feedbackPhases.contains(widget.state.phase);

    if (wasInFeedback && !nowInFeedback) {
      _showArrows = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final engineEnabled = ref.watch(engineEnabledProvider);
        final state = widget.state;
        final notifier = widget.notifier;
        final orientation = ref.watch(boardOrientationProvider(state.game));
        final boardWidget = _buildBoardWidget(orientation, state, notifier);
        final messagesWidget = TrainerMessagePanel(
          slot1: TrainerMessageMapper.slot1(state),
          slot2: TrainerMessageMapper.slot2(state),
          slotMinHeight: 60,
        );
        final actionBar = HabitTrainerActionBar(
          state: state,
          notifier: notifier,
          showArrows: _showArrows,
          onToggleArrows: () => setState(() => _showArrows = !_showArrows),
        );
        final enginePanel = engineEnabled
            ? EnginePanelWidget(fen: state.browseFen)
            : null;
        final moveNavigator = state.moves.isNotEmpty
            ? BoardNavigatorBar(
                state: state,
                onGoTo: notifier.goTo,
                layout: BoardNavigatorLayout.auto,
              )
            : null;

        // Same right-panel content for both orientations; AdaptiveChessBoardDetailLayout
        // decides whether it sits below (portrait) or beside (landscape) the board.
        return AdaptiveChessBoardDetailLayout(
          board: boardWidget,
          boardBottom: moveNavigator,
          rightPanel: Column(
            children: [
              messagesWidget,
              actionBar,
              ?enginePanel,
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  /// Creates the [ChessBoardWidget] with proper mapping of board params and
  /// arrows.
  ChessBoardWidget _buildBoardWidget(
    bool orientation,
    HabitTrainerState state,
    HabitTrainer notifier,
  ) {
    return ChessBoardWidget(
      params: notifier.buildBoardWidgetParams(),
      orientation: orientation ? Side.white : Side.black,
      onMove: onMove(notifier),
      shapes: _showArrows ? TrainerArrowMapper.arrowShapes(state) : ISet(),
      showEngineArrows:
          state.phase != HabitTrainerPhase.habit11GuessingOpponentMove,
    );
  }
}
