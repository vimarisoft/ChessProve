import 'package:chess_prove/presentation/shared/widgets/app_logo.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:chess_prove/domain/entities/home_action.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/home/home_action_mapper.dart';
import 'package:chess_prove/presentation/home/home_destinations.dart';
import 'package:chess_prove/presentation/home/home_provider.dart';
import 'package:chess_prove/presentation/home/widgets/home_action_tile.dart';
import 'package:chess_prove/presentation/home/widgets/home_destination_card.dart';
import 'package:chess_prove/presentation/shared/adaptive/adaptive_breakpoints.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/engine/engine_repository_provider.dart';
import 'package:chess_prove/presentation/shared/error_actions/error_action_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

/// Maximum width of a destination card; the grid fits as many as it can.
const double _kDestinationMaxWidth = 140.0;

/// Fixed height of a destination card.
const double _kDestinationHeight = 112.0;

/// Public repository with the complete source of the app.
final Uri _kSourceUrl = Uri.parse('https://github.com/vimarisoft/ChessProve');

/// Entry screen with two units: the main actions of the app (train and
/// view) and a card "for you" with everything the use case suggests, in the
/// order it returns it.
///
/// With enough width (tablet) the units sit side by side; otherwise they
/// stack in a single scroll.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// Opens [route] with an optional screen configuration and recomputes the
  /// actions when the user comes back.
  Future<void> _open(String route, {Object? extra}) async {
    await context.push<void>(route, extra: extra);
    if (mounted) {
      ref.invalidate(homeActionsProvider);

      // Releases the engine once when the home is created, so a hot restart
      // is safe after passing through it.
      if (kDebugMode) {
        ref.invalidate(engineRepositoryProvider);
        ref.read(engineEnabledProvider.notifier).disable();
      }
    }
  }

  /// A single action opens its screen directly; several let the user choose
  /// in a bottom sheet.
  Future<void> _onActionTap(HomeActionView view) async {
    final chosen = view.actions.length == 1
        ? view.actions.first
        : await showErrorActionSheet(
            context,
            filterLabels: view.filterLabels,
            actions: view.actions,
          );
    if (chosen == null || !mounted) return;
    await _open(chosen.route, extra: chosen.extra);
  }

  /// Shows the standard About dialog with the app identity and credits.
  void _showAbout() {
    final l10n = AppLocalizations.of(context);
    showAboutDialog(
      context: context,
      applicationName: l10n.appTitle,
      applicationIcon: const AppLogo(size: 48),
      applicationLegalese: '© 2026 Vimarisoft',
      children: [
        const SizedBox(height: 16),
        Text(l10n.appTagline),
        const SizedBox(height: 8),
        Text(l10n.aboutCredits),
        TextButton(
          onPressed: () =>
              launchUrl(_kSourceUrl, mode: LaunchMode.externalApplication),
          child: Text(l10n.aboutSourceCode),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final core = _CoreUnit(onOpen: _open);
    final forYou = _ForYouUnit(
      actions: ref.watch(homeActionsProvider),
      onTap: _onActionTap,
    );

    return Scaffold(
      appBar: AppBar(
        title: _HomeTitle(title: l10n.appTitle, tagline: l10n.appTagline),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: MaterialLocalizations.of(
              context,
            ).aboutListTileTitle(l10n.appTitle),
            onPressed: _showAbout,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Some MIUI devices deliver a first frame with zero width. Nothing is built
          // until real metrics arrive; LayoutBuilder rebuilds when they do.
          if (constraints.maxWidth == 0) {
            return const SizedBox.shrink();
          }
          if (constraints.maxWidth >= kTabletBreakpoint) {
            return Row(
              children: [
                Expanded(child: _ScrollPage(child: core)),
                const VerticalDivider(width: 1),
                Expanded(child: _ScrollPage(child: forYou)),
              ],
            );
          }
          return _ScrollPage(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [core, const SizedBox(height: 16), forYou],
            ),
          );
        },
      ),
    );
  }
}

/// App bar title: the logo next to the app name and its tagline.
class _HomeTitle extends StatelessWidget {
  final String title;
  final String tagline;

  const _HomeTitle({required this.title, required this.tagline});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const AppLogo(size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title),
              Text(
                tagline,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Scrollable page with the standard padding.
class _ScrollPage extends StatelessWidget {
  final Widget child;

  const _ScrollPage({required this.child});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

/// Unit 1: the main actions of the app, one grid per section.
class _CoreUnit extends StatelessWidget {
  final ValueChanged<String> onOpen;

  const _CoreUnit({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final section in homeSections(l10n)) ...[
          Text(section.title, style: theme.textTheme.titleMedium),
          Text(
            section.subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: _kDestinationMaxWidth,
              mainAxisExtent: _kDestinationHeight,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            children: [
              for (final destination in section.destinations)
                HomeDestinationCard(
                  destination: destination,
                  onTap: () => onOpen(destination.route),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

/// Unit 2: one card with a row per home action. It does not know the
/// message types: each view says whether it is tappable.
class _ForYouUnit extends StatelessWidget {
  final AsyncValue<List<HomeAction>> actions;
  final ValueChanged<HomeActionView> onTap;

  const _ForYouUnit({required this.actions, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Card.filled(
      color: theme.colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(l10n.homeForYou, style: theme.textTheme.titleMedium),
          ),
          actions.when(
            // Keeps the previous list on screen while it is being recomputed.
            skipLoadingOnReload: true,
            loading: () => Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(
                      l10n.analyzing,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.homeActionsLoadError),
            ),
            data: (list) => Column(
              children: [
                for (final action in list)
                  _row(action.view(l10n, theme.colorScheme)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(HomeActionView view) => HomeActionTile(
    view: view,
    onTap: view.actions.isEmpty ? null : () => onTap(view),
  );
}
