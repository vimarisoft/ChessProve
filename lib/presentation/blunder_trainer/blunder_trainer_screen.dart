// presentation/blunder_trainer/blunder_trainer_screen.dart

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/use_cases/games/import_games_params.dart';

import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_board_notifier.dart';
import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_board_state.dart';
import 'package:chess_prove/presentation/games/games_screen_providers.dart';

import '../shared/adaptive/adaptive_app_bar.dart';
import 'blunder_trainer_app_bar_actions.dart';
import 'blunder_trainer_criteria_sheet.dart';
import 'blunder_trainer_exercise_widget.dart';
import 'blunder_trainer_notifier.dart';
import 'blunder_trainer_results_widget.dart';
import 'blunder_trainer_state.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerScreen
// ─────────────────────────────────────────────────────────────────────────────

/// Root screen for the blunder-trainer feature.
///
/// Owns the single [Scaffold] for the entire training flow and switches its
/// body between three phase widgets based on [BlunderTrainerState.phase]:
///
/// | Phase      | Body widget shown                          |
/// |------------|----------------------------------------------|
/// | criteria   | [_CriteriaPhaseBody] — a prompt to open      |
/// |            | the criteria sheet before starting.          |
/// | training   | [BlunderTrainerExerciseWidget] — the         |
/// |            | interactive board + answer/feedback panel.   |
/// | results    | [BlunderTrainerResultsWidget] — session      |
/// |            | summary statistics.                          |
///
/// ## AppBar
///
/// The AppBar adapts to the current phase:
///
/// - **Criteria phase**: plain title, back button to home.
/// - **Training phase**: [AdaptiveAppBar] with a position counter
///   (`N/T`) and, once the current position has been answered, the shared
///   board actions (engine, flip board, view on Lichess) plus "Reviewed" for
///   error positions — see [buildBlunderTrainerAppBarActions]. Before
///   answering, the actions list is empty: offering engine/exploration tools
///   while the user is still deciding would defeat the exercise. A "Finish"
///   text button is always available to end the session early.
/// - **Results phase**: plain title, back button to home.
///
/// Using [AdaptiveAppBar] — the same AppBar used by the blunder
/// review screen — gives the trainer the same overflow-menu behavior and
/// visual style, so users recognize the controls from one screen to the
/// other.
///
/// ## Navigation
///
/// The screen is pushed onto the go_router stack by its parent (e.g. the home
/// screen or the blunder review screen). All three phases live inside this
/// single route — no child routes are created — so the Android back button
/// and the AppBar back arrow always pop the entire training session.
///
/// ## Why one Scaffold for all phases
///
/// Keeping a single Scaffold avoids hero-animation glitches that can occur
/// when transitioning between named routes and ensures the Riverpod
/// [blunderTrainerNotifierProvider] is scoped to this screen's lifetime
/// without any explicit [ProviderScope] overrides.
class BlunderTrainerScreen extends ConsumerStatefulWidget {
  /// Criteria the setup sheet opens with; null leaves the sheet closed.
  final BlunderTrainerCriteria? suggestedCriteria;

  const BlunderTrainerScreen({super.key, this.suggestedCriteria});

  @override
  ConsumerState<BlunderTrainerScreen> createState() =>
      _BlunderTrainerScreenState();
}

class _BlunderTrainerScreenState extends ConsumerState<BlunderTrainerScreen> {
  @override
  void initState() {
    super.initState();
    final criteria = widget.suggestedCriteria;
    if (criteria == null) return;
    // Providers cannot be modified during initState, so it runs after the
    // first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final notifier = ref.read(blunderTrainerProvider.notifier);
      notifier.suggestCriteria(criteria);
      // Without stored games the setup sheet is pointless; the body shows
      // the import prompt instead.
      final hasNoGames = await ref.read(hasNoLocalGamesProvider.future);
      if (!mounted || hasNoGames) return;
      showBlunderTrainerCriteriaSheet(
        context: context,
        initialCriteria: criteria,
        onConfirm: notifier.startSession,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(blunderTrainerProvider);
    final notifier = ref.read(blunderTrainerProvider.notifier);
    // Null while loading or on error, which keeps the normal flow.

    final hasNoGames = ref.watch(hasNoLocalGamesProvider).value ?? false;
    final isImporting = ref.watch(syncGamesProvider).isLoading;

    return PopScope(
      // While training, back (gesture or button) asks for confirmation and
      // ends the session through the results screen instead of popping.
      canPop: state.phase != BlunderTrainerPhase.training,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmExit(context, notifier);
      },
      child: Scaffold(
        appBar:
            //surround the appBar to be able to redraw it when board changes
            //and disable the show arrows icon when the position is not the
            //blunder pre-position
            PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight),
              child: Consumer(
                builder: (context, ref, child) {
                  late final BlunderTrainerBoardState? boardState;
                  if (state.positions.isNotEmpty) {
                    final position = state.positions[state.currentIndex];
                    final gameMove = position.gameMove;
                    final allMoves = position.allMoves;
                    final fen = position.fen;
                    boardState = ref.watch(
                      blunderTrainerBoardProvider(gameMove, allMoves, fen),
                    );
                  } else {
                    boardState = null;
                  }
                  return _buildAppBar(
                    context,
                    ref,
                    state,
                    notifier,
                    boardState,
                  );
                },
              ),
            ),
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: switch (state.phase) {
              // ── Criteria phase ─────────────────────────────────────────────
              BlunderTrainerPhase.criteria => _CriteriaPhaseBody(
                key: const ValueKey('criteria'),
                isLoading: state.isLoadingBatch,
                loadError: state.loadError,
                initialCriteria: state.criteria,
                hasNoGames: hasNoGames,
                isImporting: isImporting,
                onStart: (criteria) => notifier.startSession(criteria),
                onImport: () => context.push('/games', extra: ImportMode.newer),
              ),

              // ── Training phase ─────────────────────────────────────────────
              BlunderTrainerPhase.training =>
                const BlunderTrainerExerciseWidget(key: ValueKey('training')),

              // ── Results phase ──────────────────────────────────────────────
              BlunderTrainerPhase.results => const BlunderTrainerResultsWidget(
                key: ValueKey('results'),
              ),
            },
          ),
        ),
      ),
    );
  }

  // ── AppBar builder ─────────────────────────────────────────────────────────

  /// Builds the AppBar content appropriate to [state.phase].
  ///
  /// The title and actions update reactively when the phase or the answer
  /// state changes, without rebuilding the entire Scaffold.
  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    WidgetRef ref,
    BlunderTrainerState state,
    BlunderTrainerNotifier notifier,
    BlunderTrainerBoardState? boardState,
  ) {
    final l10n = AppLocalizations.of(context);
    final positions = state.positions;
    final currentIndex = state.currentIndex;

    return switch (state.phase) {
      // ── Criteria AppBar ────────────────────────────────────────────────────
      BlunderTrainerPhase.criteria => AppBar(
        title: Text(l10n.blunderTrainerTitle),
      ),

      // ── Training AppBar ────────────────────────────────────────────────────
      // Built with AdaptiveMasterDetailAppBar for visual consistency with the
      // blunder review screen. The action list comes from
      // buildBlunderTrainerAppBarActions, which returns an empty list until
      // the current position has been answered.
      BlunderTrainerPhase.training => AdaptiveAppBar(
        title: positions.isNotEmpty
            ? l10n.trainingProgress(currentIndex + 1, positions.length)
            : l10n.training,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          // Confirm before discarding an in-progress session.
          onPressed: () => _confirmExit(context, notifier),
        ),
        actions: positions.isEmpty || currentIndex >= positions.length
            ? const []
            : buildBlunderTrainerAppBarActions(
                ref: ref,
                position: positions[currentIndex],
                isAnswered: state.isAnswered,
                atProblem: boardState?.atFocusPosition ?? false,
                blunderTrainerBoardState: boardState,
              ),
      ),

      // ── Results AppBar ─────────────────────────────────────────────────────
      BlunderTrainerPhase.results => AppBar(title: Text(l10n.trainingResults)),
    };
  }

  // ── Confirm exit dialog ────────────────────────────────────────────────────

  /// Shows a confirmation dialog before abandoning an in-progress training
  /// session via the system back button or the AppBar back arrow.
  ///
  /// If the user confirms, [BlunderTrainerNotifier.finish] is called so the
  /// results screen is shown with whatever stats were accumulated, rather than
  /// discarding the session silently.
  Future<void> _confirmExit(
    BuildContext context,
    BlunderTrainerNotifier notifier,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.endTrainingQuestion),
        content: Text(l10n.endTrainingBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.actionFinish),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      notifier.finish();
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _CriteriaPhaseBody
// ─────────────────────────────────────────────────────────────────────────────

/// The body shown during [BlunderTrainerPhase.criteria].
///
/// Presents a brief description of the training mode and a prominent
/// "Configure and start" button that opens [BlunderTrainerCriteriaSheet].
///
/// Also renders an error message when the previous [startSession] call failed
/// (e.g. no positions matched the chosen criteria) so the user can adjust the
/// filters and try again.
class _CriteriaPhaseBody extends StatelessWidget {
  final bool isLoading;
  final String? loadError;
  final BlunderTrainerCriteria? initialCriteria;

  /// True when no games are stored; the import prompt replaces the start button.
  final bool hasNoGames;

  /// True while a Lichess import runs; keeps the import button disabled.
  final bool isImporting;
  final ValueChanged<BlunderTrainerCriteria> onStart;
  final VoidCallback onImport;
  const _CriteriaPhaseBody({
    super.key,
    required this.isLoading,
    required this.loadError,
    required this.initialCriteria,
    required this.hasNoGames,
    required this.isImporting,
    required this.onStart,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Icon ────────────────────────────────────────────────────────
            Icon(
              Icons.psychology_alt_rounded,
              size: 72,
              color: theme.colorScheme.secondary,
            ),
            const SizedBox(height: 20),

            // ── Title ────────────────────────────────────────────────────────
            Text(
              l10n.blunderTrainerTitle,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),

            // ── Description ──────────────────────────────────────────────────
            Text(
              l10n.blunderTrainerIntro,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),

            // ── Error message from previous failed start ───────────────────
            if (loadError != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: theme.colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        loadError!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            // ── Import prompt / loading / start button ─────────────────────
            if (hasNoGames) ...[
              Text(
                l10n.blunderTrainerNoGames,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              // Disabled while an import runs so two imports never overlap.
              FilledButton.icon(
                icon: const Icon(Icons.download_rounded),
                label: Text(l10n.importGames),
                onPressed: isImporting ? null : onImport,
              ),
            ] else if (isLoading)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(l10n.preparingPositions),
                ],
              )
            else
              FilledButton.icon(
                icon: const Icon(Icons.tune_rounded),
                label: Text(l10n.setupAndStart),
                onPressed: () => showBlunderTrainerCriteriaSheet(
                  context: context,
                  initialCriteria: initialCriteria,
                  onConfirm: onStart,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
