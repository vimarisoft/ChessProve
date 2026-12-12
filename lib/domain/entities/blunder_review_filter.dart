// domain/entities/blunder_review_filter.dart

import 'blunder_common_criteria.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderReviewSortOrder
// ─────────────────────────────────────────────────────────────────────────────

/// Display ordering for the blunder review master list.
///
/// Unlike [BlunderTrainerSortOrder], this only affects how an already-loaded
/// list is presented — it never restricts which items are loaded.
enum BlunderReviewSortOrder {
  /// Largest evaluation loss first (default). Mate-related moves sort first.
  byLossDesc,

  /// Most recent game first.
  byDateDesc,

  /// Oldest game first.
  byDateAsc,
}

// ─────────────────────────────────────────────────────────────────────────────
// BlunderReviewFilter
// ─────────────────────────────────────────────────────────────────────────────

/// Filter and sort settings for the blunder review master list.
///
/// Wraps [BlunderCommonCriteria] — the predicates shared with the blunder
/// trainer — plus [sort], which is specific to review because it orders an
/// already-loaded in-memory list rather than restricting a query.
class BlunderReviewFilter {
  final BlunderCommonCriteria common;
  final BlunderReviewSortOrder sort;

  const BlunderReviewFilter({
    this.common = const BlunderCommonCriteria(),
    this.sort = BlunderReviewSortOrder.byLossDesc,
  });

  BlunderReviewFilter copyWith({
    BlunderCommonCriteria? common,
    BlunderReviewSortOrder? sort,
  }) {
    return BlunderReviewFilter(
      common: common ?? this.common,
      sort: sort ?? this.sort,
    );
  }

  /// Total active filter count, delegating to [common] since [sort] is
  /// deliberately excluded — changing sort order never reduces the number of
  /// visible items.
  int get activeFilterCount => common.activeFilterCount;

  bool get isDefault =>
      common.isDefault && sort == BlunderReviewSortOrder.byLossDesc;
}
