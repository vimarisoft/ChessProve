import 'package:chess_prove/core/config/suggestion_config.dart';

import 'package:chess_prove/domain/use_cases/errors/build_training_suggestions.dart';
import 'package:chess_prove/domain/use_cases/errors/providers/compare_tag_stats_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'build_training_suggestions_provider.g.dart';

@riverpod
BuildTrainingSuggestions buildTrainingSuggestions(Ref ref) {
  return BuildTrainingSuggestions(
    compareTagStats: ref.watch(compareTagStatsProvider),
    config: SuggestionConfig(),
  );
}
