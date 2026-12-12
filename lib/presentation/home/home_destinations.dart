import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/core/config/feature_flags.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/error_actions/blunder_actions.dart';

/// A navigation entry of the home screen.
class HomeDestination {
  final String title;
  final IconData icon;
  final String route;

  const HomeDestination({
    required this.title,
    required this.icon,
    required this.route,
  });
}

/// A titled group of [HomeDestination]s with a one-line explanation.
class HomeSection {
  final String title;
  final String subtitle;
  final List<HomeDestination> destinations;

  const HomeSection({
    required this.title,
    required this.subtitle,
    required this.destinations,
  });
}

/// Main actions of the app, grouped by purpose.
List<HomeSection> homeSections(AppLocalizations l10n) => [
  HomeSection(
    title: l10n.homeSectionView,
    subtitle: l10n.homeSectionViewSubtitle,
    destinations: [
      HomeDestination(
        title: l10n.homeViewGames,
        icon: Icons.history,
        route: '/games',
      ),
      HomeDestination(
        title: l10n.homeViewBlunders,
        icon: kBlundersViewerIcon,
        route: '/blunders',
      ),
      if (kOpeningsEnabled)
        HomeDestination(
          title: l10n.homeViewOpenings,
          icon: Icons.menu_book_outlined,
          route: '/openings',
        ),
    ],
  ),
  HomeSection(
    title: l10n.homeSectionTrain,
    subtitle: l10n.homeSectionTrainSubtitle,
    destinations: [
      HomeDestination(
        title: l10n.homeBlunderTrainer,
        icon: kBlunderTrainerIcon,
        route: '/blunder-trainer',
      ),
      if (kOpeningsEnabled)
        HomeDestination(
          title: l10n.homeOpeningTrainer,
          icon: Icons.school_outlined,
          route: '/opening-trainer',
        ),
      HomeDestination(
        title: l10n.homeHabitTrainer,
        icon: Icons.repeat,
        route: '/habit-trainer',
      ),
    ],
  ),
];
