// domain/entities/tag_trend.dart

import 'move_tag.dart';

/// How often [tag] appears among the errors of the current window compared
/// with the previous one. Shares are fractions in [0, 1]; a positive
/// [change] means the tag got worse.
class TagTrend {
  const TagTrend({
    required this.tag,
    required this.currentCount,
    required this.currentTotal,
    required this.previousCount,
    required this.previousTotal,
  });

  final MoveTag tag;
  final int currentCount;
  final int currentTotal;
  final int previousCount;
  final int previousTotal;

  double get currentShare =>
      currentTotal == 0 ? 0 : currentCount / currentTotal;

  double get previousShare =>
      previousTotal == 0 ? 0 : previousCount / previousTotal;

  /// Current share minus previous share.
  double get change => currentShare - previousShare;
}
