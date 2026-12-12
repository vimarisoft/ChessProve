// domain/use_cases/errors/providers/compare_tag_stats_provider.dart

import 'package:chess_prove/core/config/suggestion_config.dart';

import 'package:chess_prove/data/repositories/error_stats_repository_provider.dart';
import 'package:chess_prove/domain/use_cases/errors/compare_tag_stats.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'compare_tag_stats_provider.g.dart';

@riverpod
CompareTagStats compareTagStats(Ref ref) {
  return CompareTagStats(
    errorStats: ref.watch(errorStatsRepositoryProvider),
    config: SuggestionConfig(),
  );
}
