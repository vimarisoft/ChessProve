// presentation/stats/tag_trends_provider.dart

import 'package:chess_prove/domain/entities/error_scope.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/domain/entities/tag_comparison.dart';
import 'package:chess_prove/domain/use_cases/errors/providers/compare_tag_stats_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'tag_trends_provider.g.dart';

/// Current vs previous window of one category under one scope. Each
/// combination is cached while the trends screen is open.
@riverpod
Future<TagComparison> tagTrends(
  Ref ref,
  ErrorScope scope,
  MoveTagCategory category,
) {
  return ref.watch(compareTagStatsProvider)(
    scope: scope,
    categories: {category},
  );
}
