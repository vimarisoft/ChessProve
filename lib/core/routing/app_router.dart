import 'package:go_router/go_router.dart';
import 'package:chess_prove/core/config/feature_flags.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/entities/game_move.dart';
import 'package:chess_prove/domain/use_cases/games/import_games_params.dart';
import 'package:chess_prove/presentation/blunder_review/blunder_review_screen.dart';
import 'package:chess_prove/presentation/blunder_review/stats/blunder_stats_screen.dart';
import 'package:chess_prove/presentation/blunder_review/stats/tag_trends_screen.dart';
import 'package:chess_prove/presentation/blunder_trainer/blunder_trainer_screen.dart';
import 'package:chess_prove/presentation/games/stats/game_stats_screen.dart';
import 'package:chess_prove/presentation/habit_trainer/habit_trainer_screen.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_screen.dart';
import 'package:chess_prove/presentation/opening_trainer/opening_trainer_screen.dart';
import '../../presentation/home/home_screen.dart';
import '../../presentation/games/games_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      name: 'home',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/games',
      name: 'games',
      builder: (context, state) =>
          GamesScreen(initialImportMode: state.extra as ImportMode?),
    ),

    GoRoute(
      path: '/blunders',
      name: 'blunders',
      builder: (context, state) => BlunderReviewScreen(
        initialCriteria: state.extra as BlunderCommonCriteria?,
      ),
    ),
    if (kOpeningsEnabled) ...[
      GoRoute(
        path: '/openings',
        name: 'openings',
        builder: (context, state) => const OpeningImprovementScreen(),
      ),
      GoRoute(
        path: '/opening-trainer',
        builder: (_, _) => const OpeningTrainerScreen(),
      ),
    ],
    GoRoute(
      path: '/habit-trainer',
      builder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return HabitTrainerScreen(
          initialFen: extra?['fen'] as String?,
          initialHistory: extra?['history'] as List<GameMove>?,
        );
      },
    ),
    GoRoute(
      path: '/blunder-trainer',
      name: 'blunderTrainer',
      builder: (context, state) => BlunderTrainerScreen(
        suggestedCriteria: state.extra as BlunderTrainerCriteria?,
      ),
    ),
    GoRoute(
      path: '/games/stats',
      name: 'gameStats',
      builder: (context, state) => const GameStatsScreen(),
    ),
    GoRoute(
      path: '/blunder-stats',
      builder: (context, state) => const BlunderStatsScreen(),
    ),
    GoRoute(
      path: '/blunder-trends',
      builder: (context, state) => const TagTrendsScreen(),
    ),
  ],
);
