// presentation/blunder_trainer/blunder_trainer_exercise_widget.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';

import 'package:chess_prove/l10n/app_localizations.dart';

import 'package:chess_prove/presentation/shared/widgets/game_info/game_info_header.dart';
import 'package:chess_prove/presentation/theme/app_colors.dart';

import 'blunder_trainer_detail_widget.dart';
import 'blunder_trainer_notifier.dart';
import 'blunder_trainer_state.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerExerciseWidget
// ─────────────────────────────────────────────────────────────────────────────

/// The main training exercise view shown during [BlunderTrainerPhase.training].
///
/// ## Structure
///
/// ```
/// ┌──────────────────────────────────────────┐
/// │  _TrainingHeader (position counter)      │
/// ├──────────────────────────────────────────┤
/// │  GameInfoHeader (players, result, etc.)  │
/// ├──────────────────────────────────────────┤
/// │  BlunderTrainerDetailWrapper              │
/// │  (board + navigator, flexible height)    │
/// ├──────────────────────────────────────────┤
/// │  _ActionPanel (headline + two buttons)   │
/// │  (same height before and after answering)│
/// └──────────────────────────────────────────┘
/// ```
///
/// ## Answer flow
///
/// 1. The board is shown at the training position with the user's move as an
///    orange arrow. No engine, no puzzle interaction — just visualization.
/// 2. The user reads the position, considers the arrow, and taps either
///    "Sí, es un error" or "No es un error".
/// 3. [BlunderTrainerNotifier.answer] is called, which:
///    - Evaluates correctness.
///    - Resets `reviewed = false` in the DB if the user failed on a reviewed
///      blunder.
///    - Updates [BlunderTrainerState.stats].
///    - Sets [BlunderTrainerState.isAnswered] = true.
/// 4. [_ActionPanel] switches its headline to the result (correct or wrong,
///    plus the kind of error) and its buttons to finish / continue. If the
///    answer changed the blunder's reviewed flag, the headline also shows the
///    same flag icon as the AppBar.
/// 5. The user taps "Continue" → [BlunderTrainerNotifier.next], or
///    "End session" → [BlunderTrainerNotifier.finish].
///
/// ## Game context
///
/// [GameInfoHeader] is rendered between the position counter and the board,
/// showing the players, ratings, result, time control, and date of the game
/// the current position was taken from. It is read from
/// `position.gameMove.game`, which is populated by the repository's
/// enrichment step (see `getErrorMovesForTraining` /
/// `getNonErrorMovesForTraining`). When `game` is null (should not normally
/// happen for training positions), the header is simply omitted.
///
/// ## Post-answer board behavior
///
/// Once [BlunderTrainerState.isAnswered] becomes true,
/// [BlunderTrainerDetailWidget] switches from a read-only board (showing
/// only the orange "your move" arrow) to a fully interactive one: the move
/// navigator unlocks for forward navigation and free exploration, a
/// Stockfish [EnginePanelWidget] becomes available, the board can be flipped,
/// and — for error positions — the Lichess judgment comment and suggested
/// variation are shown below the board. The AppBar for this phase
/// ([BlunderTrainerScreen]) gains the corresponding actions (engine, flip
/// board, show in Lichess, mark as reviewed) only once answered; see
/// [buildBlunderTrainerAppBarActions].
class BlunderTrainerExerciseWidget extends ConsumerWidget {
  const BlunderTrainerExerciseWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(blunderTrainerProvider);

    final notifier = ref.read(blunderTrainerProvider.notifier);

    // Loading state between batches.
    if (state.isLoadingBatch) {
      return const Center(child: CircularProgressIndicator());
    }

    // Batch load error.
    if (state.loadError != null) {
      return _ErrorView(
        message: state.loadError!,
        onRetry: () => notifier.next(),
      );
    }

    final positions = state.positions;
    if (positions.isEmpty || state.currentIndex >= positions.length) {
      return Center(child: Text(l10n.noMorePositions));
    }

    final position = positions[state.currentIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Position counter header ────────────────────────────────────────
        _TrainingHeader(
          current: state.currentIndex + 1,
          total: positions.length,
          stats: state.stats,
        ),

        // ── Board + navigator ──────────────────────────────────────────────
        // Flexible so it takes all available space not claimed by the panels.
        Flexible(
          child: BlunderTrainerDetailWidget(
            // Key on position identity so the wrapper reinitializes when the
            // position changes, exactly as AdaptiveMasterDetail does with
            // KeyedSubtree for BlunderDetailWrapper.
            key: ValueKey(
              '${position.gameMove.gameId}_'
              '${position.gameMove.moveNumber}_'
              '${position.gameMove.halfMove}',
            ),
            position: position,
            isAnswered: state.isAnswered,
          ),
        ),

        // ── Answer / result panel ──────────────────────────────────────────
        _ActionPanel(
          isAnswered: state.isAnswered,
          isCorrect: state.lastAnswerCorrect ?? false,
          position: position,
          onAnswer: notifier.answer,
          onContinue: notifier.next,
          onFinish: notifier.finish,
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _TrainingHeader
// ─────────────────────────────────────────────────────────────────────────────

/// Small header strip showing the current position index, batch size, and a
/// compact accuracy indicator so the user can track progress at a glance.
class _TrainingHeader extends StatelessWidget {
  final int current;
  final int total;
  final BlunderTrainerStats stats;

  const _TrainingHeader({
    required this.current,
    required this.total,
    required this.stats,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // Position counter.
          Text(
            l10n.positionProgress(current, total),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          // Live accuracy badge — shown only after at least one answer.
          if (stats.seen > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                l10n.blundersDetectedPct(stats.errorAccuracy.round()),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
// ─────────────────────────────────────────────────────────────────────────────
// _ActionPanel
// ─────────────────────────────────────────────────────────────────────────────

/// Bottom panel with a one-line headline and a row of two buttons.
///
/// Before answering it asks whether the move was a blunder (yes / no); after
/// answering it shows the result and the finish / continue buttons. Both
/// phases share the same structure and compact buttons, so the panel keeps
/// the same height and the board above does not resize. Its content is
/// capped in width so the buttons stay small on tablets.
class _ActionPanel extends StatelessWidget {
  final bool isAnswered;
  final bool isCorrect;
  final BlunderTrainerPosition position;
  final ValueChanged<bool> onAnswer;
  final VoidCallback onContinue;
  final VoidCallback onFinish;

  const _ActionPanel({
    required this.isAnswered,
    required this.isCorrect,
    required this.position,
    required this.onAnswer,
    required this.onContinue,
    required this.onFinish,
  });

  static const _maxContentWidth = 420.0;

  static const _buttonStyle = ButtonStyle(
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    minimumSize: WidgetStatePropertyAll(Size(0, 40)),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxContentWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeadline(context),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: isAnswered
                    ? _buildResultButtons(context)
                    : _buildAnswerButtons(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The question before answering, or the result icon and text afterwards.
  /// Always a single line, with a minimum height so both phases match.
  Widget _buildHeadline(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    var text = l10n.wasThisMoveABlunder;
    Color? color;
    IconData? icon;
    final newReviewed = _newReviewed;

    if (isAnswered) {
      color = isCorrect ? context.appColors.success : theme.colorScheme.error;

      icon = isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded;
      text = _resultText(l10n);
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (newReviewed != null) ...[
            const SizedBox(width: 6),
            Icon(
              newReviewed ? Icons.task_alt : Icons.radio_button_unchecked,
              color: color,
              size: 20,
              semanticLabel: newReviewed
                  ? l10n.markedAsReviewedNote
                  : l10n.markedAsUnreviewedNote,
            ),
          ],
        ],
      ),
    );
  }

  /// The reviewed flag after answering, or null when answering did not change it.
  bool? get _newReviewed {
    if (!isAnswered || !position.isError) return null;
    final reviewed = position.gameMove.gameMoveAnnotation?.reviewed;
    if (!isCorrect && reviewed == true) return false;
    if (isCorrect && reviewed == false) return true;
    return null;
  }

  /// Result headline; for blunders it includes whether it was an own mistake
  /// or a missed opportunity.
  String _resultText(AppLocalizations l10n) {
    if (!position.isError) {
      return isCorrect
          ? l10n.answerCorrectNotBlunder
          : l10n.answerWrongNotBlunder;
    }
    final isMissed =
        position.gameMove.gameMoveAnnotation?.tags.contains(
          MoveTag.originOpponentErrorMissed,
        ) ??
        false;
    final kind = isMissed ? 'missed' : 'own';
    return isCorrect
        ? l10n.answerCorrectWasBlunder(kind)
        : l10n.answerWrongWasBlunder(kind);
  }

  Widget _buildAnswerButtons(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final success = context.appColors.success;

    return Row(
      key: const ValueKey('answer'),
      children: [
        Expanded(
          child: FilledButton.icon(
            style: _buttonStyle.copyWith(
              backgroundColor: WidgetStatePropertyAll(scheme.error),
              foregroundColor: WidgetStatePropertyAll(scheme.onError),
            ),
            icon: const Icon(Icons.crisis_alert),
            label: Text(l10n.yes),
            onPressed: () => onAnswer(true),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            style: _buttonStyle.copyWith(
              backgroundColor: WidgetStatePropertyAll(success),
              foregroundColor: WidgetStatePropertyAll(success.onColor),
            ),
            icon: const Icon(Icons.check_circle_outline),
            label: Text(l10n.no),
            onPressed: () => onAnswer(false),
          ),
        ),
      ],
    );
  }

  Widget _buildResultButtons(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Row(
      key: const ValueKey('result'),
      children: [
        Expanded(
          child: OutlinedButton(
            style: _buttonStyle,
            onPressed: onFinish,
            child: Text(l10n.endSession),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton(
            style: _buttonStyle,
            onPressed: onContinue,
            child: Text(l10n.actionContinue),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _ErrorView
// ─────────────────────────────────────────────────────────────────────────────

/// Shown when a batch reload fails. Offers a retry button.
class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.refresh),
              label: Text(l10n.actionRetry),
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
