import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:chess_prove/domain/use_cases/games/import_games_params.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/blunder_review/blunder_single_detail_screen.dart';

import 'package:chess_prove/presentation/games/games_screen_providers.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_single_detail_screen.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';
import 'package:chess_prove/presentation/shared/extensions/move_error_extensions.dart';
import 'package:chess_prove/presentation/shared/widgets/blunder_type_badge.dart';
import 'package:chess_prove/presentation/shared/widgets/improvement_list_item.dart';
import 'package:chess_prove/presentation/theme/app_colors.dart';

import '../providers/user_provider.dart';
import '../../domain/entities/game.dart';
import '../../domain/entities/game_move.dart';

// ── Screen ────────────────────────────────────────────────────────────────────
/// Default number of games a single import.
const int kDefaultImportGames = kMaxImportGames ~/ 2;

class GamesScreen extends ConsumerStatefulWidget {
  /// When set, the import dialog opens on this mode as soon as the screen
  /// is shown.
  final ImportMode? initialImportMode;

  const GamesScreen({super.key, this.initialImportMode});

  @override
  ConsumerState<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends ConsumerState<GamesScreen> {
  @override
  void initState() {
    super.initState();
    final mode = widget.initialImportMode;
    if (mode == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Skips the dialog when an import is already running.
      if (!mounted || ref.read(syncGamesProvider).isLoading) return;
      _showImportDialog(context, ref, initialMode: mode);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isTablet = MediaQuery.of(context).size.width >= 600;

    final gamesAsync = ref.watch(localGamesStreamProvider);
    final syncState = ref.watch(syncGamesProvider);

    return Scaffold(
      appBar: _GamesAppBar(
        isSyncing: ref.watch(syncGamesProvider).isLoading,
        onSync: () => _showImportDialog(context, ref),
        onStats: () => context.push('/games/stats'),
      ),

      body: gamesAsync.when(
        skipLoadingOnReload: true,
        loading: () => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(l10n.loadingGames),
            ],
          ),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: context.appColors.blunder,
                ),
                const SizedBox(height: 16),
                Text(
                  error.toString(),
                  style: const TextStyle(fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.refresh(localGamesStreamProvider),
                  child: Text(l10n.actionRetry),
                ),
              ],
            ),
          ),
        ),
        data: (games) {
          if (games.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(l10n.noGamesSaved),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => syncState.isLoading
                        ? null
                        : _showImportDialog(context, ref),
                    child: syncState.isLoading
                        ? CircularProgressIndicator()
                        : Text(l10n.importNow),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.all(isTablet ? 24 : 16),
            itemCount: games.length,
            itemBuilder: (context, index) {
              return _GameCard(game: games[index]);
            },
          );
        },
      ),
    );
  }
}

/// Shows a modal dialog that allows the user to configure and trigger a game import
/// from Lichess.
///
/// The dialog adapts to the available known usernames:
/// - If [userNamesProvider] returns a non-empty list, a dropdown is shown with
///   the most common username pre-selected, plus an "Other..." option that reveals
///   a free-text field.
/// - If the list is empty, a plain text field is shown directly so the user can
///   type any Lichess username.
///
/// Import options:
/// - [ImportMode.newer]: import the N most recent games after the last stored one.
/// - [ImportMode.older]: import the N oldest games before the first stored one.
/// - [ImportMode.dateRange]: import all games within a start/end date range,
///   chosen via the system date picker.
///
/// The mode dropdown starts on [initialMode] (defaults to
/// [ImportMode.newer]).
///
/// On confirmation, dispatches [ImportGamesParams] to [syncGamesProvider].
Future<void> _showImportDialog(
  BuildContext context,
  WidgetRef ref, {
  ImportMode? initialMode,
}) async {
  final l10n = AppLocalizations.of(context);
  // ── Local dialog state ─────────────────────────────────────────────────────
  ImportMode selectedMode = initialMode ?? ImportMode.newer;
  int count = kDefaultImportGames;
  DateTime? startDate;
  DateTime? endDate;

  // selectedAlias holds the value chosen from the dropdown (known usernames).
  // customAlias holds the value typed manually when "Other..." is selected or
  // when the alias list is empty.
  // isCustomAlias tracks which input is active.
  String? selectedAlias;
  String customAlias = '';
  bool isCustomAlias = false;

  await showDialog(
    context: context,
    builder: (ctx) {
      // Consumer is required here because showDialog creates a new widget tree
      // that does not inherit the parent's Riverpod scope for reactivity.
      // Without it, ref.watch inside StatefulBuilder never triggers rebuilds.
      return Consumer(
        builder: (context, ref, _) {
          final aliasesAsync = ref.watch(userNamesProvider);

          return StatefulBuilder(
            builder: (context, setState) {
              return AlertDialog(
                title: Text(l10n.importGames),

                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppLocalizations.of(
                          context,
                        ).onlyAnalyzedNote(kMaxImportGames),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      // ── Username selector ────────────────────────────────
                      aliasesAsync.when(
                        data: (aliases) {
                          // Pre-select the most common username (first in list)
                          // only on the first data arrival.
                          if (selectedAlias == null && aliases.isNotEmpty) {
                            selectedAlias = aliases.first;
                          }

                          // When no known usernames exist, skip the dropdown
                          // and show a plain text field so the user can type
                          // any valid Lichess username directly.
                          if (aliases.isEmpty) {
                            return TextField(
                              autofocus: true,
                              decoration: InputDecoration(
                                labelText: l10n.lichessUser,
                                hintText: l10n.typeYourUsername,
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (value) {
                                customAlias = value;
                                isCustomAlias = true;
                              },
                            );
                          }

                          // When known usernames are available, show a dropdown.
                          // The sentinel value '__custom__' represents the
                          // "Other..." option that reveals a free-text field.
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DropdownButtonFormField<String>(
                                initialValue: isCustomAlias
                                    ? '__custom__'
                                    : selectedAlias,
                                decoration: InputDecoration(
                                  labelText: l10n.lichessUser,
                                  border: OutlineInputBorder(),
                                ),
                                items: [
                                  ...aliases.map(
                                    (alias) => DropdownMenuItem(
                                      value: alias,
                                      child: Text(alias),
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: '__custom__',
                                    child: Text(l10n.otherOption),
                                  ),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    if (value == '__custom__') {
                                      isCustomAlias = true;
                                    } else {
                                      isCustomAlias = false;
                                      selectedAlias = value;
                                    }
                                  });
                                },
                              ),

                              // Free-text field shown only when "Other..." is
                              // selected from the dropdown.
                              if (isCustomAlias) ...[
                                const SizedBox(height: 12),
                                TextField(
                                  autofocus: true,
                                  decoration: InputDecoration(
                                    labelText: l10n.typeTheUsername,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (value) => customAlias = value,
                                ),
                              ],
                            ],
                          );
                        },
                        loading: () => const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        error: (err, _) =>
                            Text(l10n.errorLoadingAliases('$err')),
                      ),

                      const SizedBox(height: 16),

                      // ── Import mode dropdown ─────────────────────────────
                      DropdownButtonFormField<ImportMode>(
                        initialValue: selectedMode,
                        decoration: InputDecoration(
                          labelText: l10n.mode,
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: ImportMode.newer,
                            child: Text(l10n.modeNewer),
                          ),
                          DropdownMenuItem(
                            value: ImportMode.older,
                            child: Text(l10n.modeOlder),
                          ),
                          DropdownMenuItem(
                            value: ImportMode.dateRange,
                            child: Text(l10n.dateRange),
                          ),
                        ],
                        onChanged: (mode) {
                          if (mode != null) {
                            setState(() => selectedMode = mode);
                          }
                        },
                      ),

                      const SizedBox(height: 16),

                      // ── Game count (newer / older modes) ────────────────
                      if (selectedMode != ImportMode.dateRange)
                        TextField(
                          decoration: InputDecoration(
                            labelText: l10n.numberOfGames,
                            hintText: '$kDefaultImportGames',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (value) => count =
                              int.tryParse(value) ?? kDefaultImportGames,
                        ),

                      // ── Date range pickers ───────────────────────────────
                      // Each date is shown as a tappable ListTile that opens
                      // the system date picker. The selected date is displayed
                      // inline once chosen.
                      if (selectedMode == ImportMode.dateRange) ...[
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            startDate == null
                                ? l10n.startDateNotSelected
                                : l10n.startDateValue(
                                    startDate!.toLocal().toString().split(
                                      ' ',
                                    )[0],
                                  ),
                          ),
                          trailing: const Icon(Icons.calendar_today),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: startDate ?? DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                            );
                            if (picked != null) {
                              setState(() => startDate = picked);
                            }
                          },
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            endDate == null
                                ? l10n.endDateNotSelected
                                : l10n.endDateValue(
                                    endDate!.toLocal().toString().split(' ')[0],
                                  ),
                          ),
                          trailing: const Icon(Icons.calendar_today),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: endDate ?? DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                            );
                            if (picked != null) {
                              setState(() => endDate = picked);
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),

                // ── Dialog actions ─────────────────────────────────────────
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(l10n.actionCancel),
                  ),
                  FilledButton(
                    onPressed: () {
                      // Resolve here, not at the top of StatefulBuilder, so that
                      // selectedAlias is guaranteed to have been assigned by the
                      // data callback before this runs.
                      final alias =
                          (isCustomAlias ? customAlias : (selectedAlias ?? ''))
                              .trim();

                      if (alias.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.usernameEmpty)),
                        );
                        return;
                      }

                      if (selectedMode == ImportMode.dateRange &&
                          (startDate == null || endDate == null)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.bothDatesRequired)),
                        );
                        return;
                      }

                      ref
                          .read(syncGamesProvider.notifier)
                          .sync(
                            ImportGamesParams(
                              username: alias,
                              mode: selectedMode,
                              count: count,
                              startDate: startDate,
                              endDate: endDate,
                            ),
                          );

                      Navigator.pop(ctx);
                    },
                    child: Text(l10n.actionImport),
                  ),
                ],
              );
            },
          );
        },
      );
    },
  );
}
// ── Game card ─────────────────────────────────────────────────────────────────

class _GameCard extends ConsumerWidget {
  final Game game;
  const _GameCard({required this.game});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: _buildResultIcon(context),
        title: Text(
          _formatTitle(l10n),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _formatSubtitle(),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            _buildBlunderIndicator(context, ref),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ID: ${game.id}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                _buildPlayersInfo(context),
                const Divider(),
                _buildGameDetails(context),
                if (game.opening != null) ...[
                  const Divider(),
                  _buildOpeningInfo(context),
                ],
                const Divider(),
                _buildBlundersList(context, ref),

                const Divider(),

                _buildImprovementsList(context, ref),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Result icon ─────────────────────────────────────────────────────────────

  /// Returns a trophy icon for white/black winner, or handshake for draw.
  ///
  /// The black-winner trophy uses [colorScheme.onSurfaceVariant] which has
  /// enough contrast on for all themes.
  Widget _buildResultIcon(BuildContext context) {
    if (game.userWon) {
      return const Icon(Icons.emoji_events, color: Colors.amber);
    } else if (game.isDraw) {
      return Icon(
        Icons.handshake,
        color: Theme.of(context).colorScheme.primary,
      );
    } else {
      return Icon(
        Icons.heart_broken,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      );
    }
  }

  String _formatTitle(AppLocalizations l10n) {
    final speed = game.speed.toUpperCase();

    final rated = game.rated ? '⭐ ${l10n.gameRated}' : '🎲 ${l10n.gameUnrated}';
    final color = game.annotation != null
        ? (game.annotation!.userIsWhite
              ? DisplayStrings.whiteSide(l10n)
              : DisplayStrings.blackSide(l10n))
        : '';
    return '$speed · $rated · $color';
  }

  String _formatSubtitle() {
    final date = DateTime.fromMillisecondsSinceEpoch(game.createdAt);
    return '${date.day}/${date.month}/${date.year}';
  }

  // ── Players info ────────────────────────────────────────────────────────────

  Widget _buildPlayersInfo(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildPlayerColumn(
          context,
          DisplayStrings.whiteSide(l10n),
          game.whiteName,
          game.whiteRating,
          game.winner == 'white',
        ),
        const Text('VS', style: TextStyle(fontWeight: FontWeight.bold)),
        _buildPlayerColumn(
          context,
          DisplayStrings.blackSide(l10n),
          game.blackName,
          game.blackRating,
          game.winner == 'black',
        ),
      ],
    );
  }

  Widget _buildPlayerColumn(
    BuildContext context,
    String label,
    String name,
    int rating,
    bool isWinner,
  ) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(name),
        Text(
          '$rating',
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (isWinner) const Icon(Icons.star, color: Colors.amber, size: 16),
      ],
    );
  }

  // ── Game details chips ──────────────────────────────────────────────────────

  Widget _buildGameDetails(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        _buildDetailChip(
          context,
          l10n.status,
          '${game.result} (${game.status})',
        ),
        if (game.clockLabel != null)
          _buildDetailChip(context, l10n.clock, game.clockLabel!),
        if (game.accuracyLabel != null)
          _buildDetailChip(context, l10n.accuracy, game.accuracyLabel!),
      ],
    );
  }

  /// Builds an informational chip for State / Clock / Precision.
  ///
  /// Previously used [Colors.grey[200]] as background which produced a
  /// near-white chip on dark themes, making the text hard to read.
  /// Now uses [colorScheme.secondaryContainer] + [colorScheme.onSecondaryContainer]
  /// — the semantic pair designed exactly for filled chip-style containers.
  Widget _buildDetailChip(BuildContext context, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: RichText(
        text: TextSpan(
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSecondaryContainer,
          ),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }

  // ── Opening info ────────────────────────────────────────────────────────────

  Widget _buildOpeningInfo(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.opening, style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(game.opening!.name),
        Builder(
          builder: (context) {
            return Text(
              'ECO: ${game.opening!.eco}',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            );
          },
        ),
      ],
    );
  }

  // ── Blunder indicator (subtitle badges) ────────────────────────────────────
  Widget _buildBlunderIndicator(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final movesAsync = ref.watch(gameMovesProvider(game.id));
    final improvementsAsync = ref.watch(gameImprovementsProvider(game.id));

    return movesAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (moves) {
        final colors = context.appColors;
        final realBlunders = moves.where((m) => m.isOwnError).toList();
        final lostOpportunities = moves
            .where((m) => m.isMissedOpportunity)
            .toList();

        final unreviewedCount = [
          ...realBlunders,
          ...lostOpportunities,
        ].where((m) => m.gameMoveAnnotation?.reviewed != true).length;

        // Improvements count: resolved separately; show 0 while loading.
        final improvementCount = improvementsAsync.when(
          data: (list) => list.length,
          loading: () => 0,
          error: (_, _) => 0,
        );

        return Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (realBlunders.isNotEmpty)
              _badge(
                context,
                '🔴 ${l10n.gameBadgeOwnBlunders(realBlunders.length)}',
                context.appColors.blunder,
              ),
            if (lostOpportunities.isNotEmpty)
              _badge(
                context,
                '🔵 ${l10n.gameBadgeMissedOpportunities(lostOpportunities.length)}',
                colors.lostOpportunity,
              ),
            // Positive feedback badge: shown only when the game has no own mistakes
            // and no missed opportunities, regardless of unreviewed or opening items.
            if (realBlunders.isEmpty && lostOpportunities.isEmpty)
              _badge(
                context,
                '${DisplayStrings.celebration} ${DisplayStrings.happyFace} ${l10n.gameBadgeNoBlunders}',
                colors.success,
              ),
            if (unreviewedCount > 0)
              _badge(
                context,
                '⚠️ ${l10n.gameBadgeUnreviewed(unreviewedCount)}',
                colors.warning,
              ),
            if (improvementCount > 0)
              _badge(
                context,
                '♟ ${l10n.gameBadgeOpeningImprovements(improvementCount)}',
                colors.openingImprovement,
              ),
          ],
        );
      },
    );
  }

  /// Builds a small coloured badge with adaptive background tint and border.
  Widget _badge(BuildContext context, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  // ── Blunders list (expanded section) ───────────────────────────────────────

  Widget _buildBlundersList(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final movesAsync = ref.watch(gameMovesStreamProvider(game.id));

    return movesAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(8),
        child: CircularProgressIndicator(),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(8),
        child: Text(l10n.errorWithDetail(error.toString())),
      ),
      data: (moves) {
        final realBlunders = moves.where((m) => m.isOwnError).toList();
        final lostOpportunities = moves
            .where((m) => m.isMissedOpportunity)
            .toList();

        final allBlunders = [...realBlunders, ...lostOpportunities];
        if (allBlunders.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              l10n.noBlundersDetected,
              style: TextStyle(
                // onSurfaceVariant replaces hardcoded Colors.grey.
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.blunders,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 8),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: allBlunders.length,
              itemBuilder: (context, index) => _BlunderRow(
                move: allBlunders[index],
                allBlunders: allBlunders,
                index: index,
                game: game,
              ),
            ),
          ],
        );
      },
    );
  }

  /// Builds the opening improvements section inside the expanded [_GameCard].
  ///
  /// Watches [gameImprovementsProvider] for the current game and renders a
  /// titled list of [ImprovementListItem] widgets. Each item is tappable but
  /// navigation to the detail screen is not yet implemented (TODO).
  ///
  /// The section is omitted entirely when there are no improvements, so the
  /// card layout is not affected for games with no opening data.
  Widget _buildImprovementsList(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final improvementsAsync = ref.watch(gameImprovementsProvider(game.id));

    return improvementsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (improvements) {
        if (improvements.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              l10n.noOpeningImprovements,
              style: TextStyle(
                // onSurfaceVariant replaces hardcoded Colors.grey.
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            Text(
              l10n.openingImprovements,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 8),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: improvements.length,
              itemBuilder: (context, index) => ImprovementListItem(
                item: improvements[index],
                isSelected: false,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => OpeningImprovementSingleDetailScreen(
                      initialDetail: improvements[index],
                      siblings: improvements,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── Blunder row ───────────────────────────────────────────────────────────────

/// A single tappable row in the blunders list inside an expanded [_GameCard].
///
/// On tap, opens [BlunderBoardScreen] with a [boardSessionProvider] seeded
/// with all blunders of the current game starting at the tapped index.
/// This gives the user the full review experience — engine panel, prev/next
/// navigation between errors, Lichess link, and correct theme support —
/// instead of the legacy SimpleBoardScreen.
///
/// colors are fully adaptive:
/// - Background tint and border use brightness-aware helpers so they are
///   readable on both light and dark themes.
/// - The "Reviewed / Unreviewed" badge uses [ThemeData.estimateBrightnessForColor]
///   to pick white or black text over the solid accent background.
class _BlunderRow extends ConsumerWidget {
  final GameMove move;

  /// All blunder moves for this game, used to seed the session so the user
  /// can navigate to the previous/next error with the AppBar arrows.
  final List<GameMove> allBlunders;

  /// Index of [move] within [allBlunders] — determines the starting position
  /// of the session.
  final int index;

  final Game game;

  const _BlunderRow({
    required this.move,
    required this.allBlunders,
    required this.index,
    required this.game,
  });

  // ── color logic ────────────────────────────────────────────────────────────

  Color _accentColor(BuildContext context) {
    final colors = context.appColors;
    if (move.isMissedOpportunity) return colors.lostOpportunity;
    final reviewed = move.gameMoveAnnotation?.reviewed ?? false;
    return reviewed ? colors.success : colors.warning;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isReviewed = move.gameMoveAnnotation?.reviewed ?? false;

    final accent = _accentColor(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BlunderSingleDetailScreen(
                initialDetail: move,
                siblings: allBlunders,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: accent.withValues(alpha: 0.40)),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Move info ──────────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              move.moveLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Type badge
                          BlunderTypeBadge(gameMove: move),
                        ],
                      ),
                      if (move.evalBefore != null && move.evalAfter != null)
                        Text(
                          '${move.evalOrMateBeforeString} ${DisplayStrings.arrowRightThick} '
                          '${move.evalOrMateAfterString}  ·  ${move.lossLabel(l10n)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // ── Review status badge ────────────────────────────────
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        isReviewed
                            ? '✓ ${l10n.reviewedSingle}'
                            : '✗ ${l10n.unreviewed}',
                        style: TextStyle(
                          color: accent.onColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(width: 8),

                // ── Navigate arrow ─────────────────────────────────────
                Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GamesAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _GamesAppBar({
    required this.isSyncing,
    required this.onSync,
    required this.onStats,
  });

  /// True while a Lichess import is running; disables the sync button.
  final bool isSyncing;

  /// Callback to trigger a new Lichess import.
  final VoidCallback onSync;

  /// Callback to navigate to the statistics screen.
  final VoidCallback onStats;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Determine how many inline icons fit next to the title.
        // Reserved: leading(56) + title(120) + overflow(48) = 224 dp.
        // Each icon is 48 dp wide.
        const double reserved = 224;
        final int inlineCount = ((constraints.maxWidth - reserved) / 48)
            .floor()
            .clamp(0, 2);

        // Actions ordered by priority (most important first).
        final actions = <_AppBarAction>[
          _AppBarAction(
            icon: isSyncing ? Icons.sync_disabled : Icons.sync,
            label: l10n.importGames,
            enabled: !isSyncing,
            onTap: onSync,
          ),
          _AppBarAction(
            icon: Icons.bar_chart,
            label: l10n.statistics,
            onTap: onStats,
          ),
        ];

        return AppBar(
          title: Text(l10n.games),
          foregroundColor: colors.onSurface,
          iconTheme: IconThemeData(color: colors.onSurface),
          actions: [
            // Inline icons (as many as fit).
            for (final action in actions.take(inlineCount))
              IconButton(
                icon: Icon(action.icon),
                tooltip: action.label,
                onPressed: action.enabled ? action.onTap : null,
              ),

            // Overflow ⋮ — always present, lists ALL actions.
            PopupMenuButton<int>(
              icon: const Icon(Icons.more_vert),
              tooltip: l10n.moreOptions,
              onSelected: (i) {
                if (actions[i].enabled) actions[i].onTap();
              },
              itemBuilder: (_) => [
                for (int i = 0; i < actions.length; i++)
                  PopupMenuItem<int>(
                    value: i,
                    enabled: actions[i].enabled,
                    child: ListTile(
                      leading: Icon(actions[i].icon),
                      title: Text(actions[i].label),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Data class for a single AppBar action entry.
class _AppBarAction {
  const _AppBarAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;
}
