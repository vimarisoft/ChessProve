// domain/entities/blunder_common_criteria.dart

import 'package:chess_prove/domain/entities/error_window.dart';

import 'blunder_entities.dart' show ReviewedFilter;
import 'division.dart' show GamePhase;
import 'move_tag.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderCommonCriteria
// ─────────────────────────────────────────────────────────────────────────────

/// Filter predicates shared by the blunder review list and the blunder
/// trainer session setup.
///
/// Both screens narrow the same pool of analyzed moves by classification
/// tags, reviewed/seen status, game phase, date range, and opening. Each
/// screen wraps this object together with the settings that are genuinely
/// screen-specific (sort order — see [BlunderReviewFilter] and
/// [BlunderTrainerCriteria]).
///
/// ## Plain class, not Freezed
///
/// [copyWith] is hand-written (not generated) so that [dateFrom] and
/// [dateTo] can be explicitly cleared to `null` via [clearDateFrom] /
/// [clearDateTo] — a distinction Freezed's generated `copyWith` cannot
/// express, since a `null` argument there means "leave unchanged".
///
/// ## Multi-select set fields
///
/// [tags] and [phases] follow the same convention: an empty set means "no
/// restriction on this dimension", a non-empty set means "only items
/// matching one of the selected values". This keeps "select all" and "no
/// filter applied" equivalent, so a freshly-reset filter and an
/// all-chips-selected filter behave identically.
class BlunderCommonCriteria {
  /// Restriction on the classification tags of the move. Within a category
  /// the selected tags are OR-ed, across categories they are AND-ed. Empty
  /// means no restriction.
  final Set<MoveTag> tags;

  /// Restriction on reviewed/seen status. See [ReviewedFilter] for the
  /// four possible states.
  final ReviewedFilter reviewedFilter;

  /// Multi-select restriction on the game phase ([GamePhase]) the move was
  /// played in. Empty means no restriction. Moves imported before this field
  /// existed have `phase == null` and are excluded whenever this set is
  /// non-empty, the same way moves with no date pass through date filters
  /// only when unrestricted.
  final Set<GamePhase> phases;

  /// Lower bound on the game date (inclusive). `null` means no lower bound.
  final DateTime? dateFrom;

  /// Upper bound on the game date (inclusive). `null` means no upper bound.
  final DateTime? dateTo;

  /// ECO super-group prefix (first letter of the ECO code, e.g. `'B'`).
  /// Empty string disables super-group filtering.
  final String ecoSuperGroup;

  /// ECO sub-group prefix (first two characters, e.g. `'B4'`). Ignored when
  /// [ecoSuperGroup] is empty.
  final String ecoGroup;

  /// Keeps only a slice of the errors that pass the other filters, most
  /// recent first (see [ErrorWindow]). `null` means no restriction.
  final ErrorWindow? window;

  const BlunderCommonCriteria({
    this.tags = const {},
    this.reviewedFilter = ReviewedFilter.all,
    this.phases = const {},
    this.dateFrom,
    this.dateTo,
    this.ecoSuperGroup = '',
    this.ecoGroup = '',
    this.window,
  });

  /// Returns a copy with the given fields replaced.
  ///
  /// [clearDateFrom] / [clearDateTo] must be `true` to remove a date bound —
  /// passing `null` for [dateFrom] / [dateTo] is interpreted as "keep the
  /// current value", matching Dart's usual copyWith convention.
  BlunderCommonCriteria copyWith({
    Set<MoveTag>? tags,
    ReviewedFilter? reviewedFilter,
    Set<GamePhase>? phases,
    DateTime? dateFrom,
    DateTime? dateTo,
    bool clearDateFrom = false,
    bool clearDateTo = false,
    String? ecoSuperGroup,
    String? ecoGroup,
    ErrorWindow? window,
    bool clearWindow = false,
  }) {
    return BlunderCommonCriteria(
      tags: tags ?? this.tags,
      reviewedFilter: reviewedFilter ?? this.reviewedFilter,
      phases: phases ?? this.phases,
      dateFrom: clearDateFrom ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearDateTo ? null : (dateTo ?? this.dateTo),
      ecoSuperGroup: ecoSuperGroup ?? this.ecoSuperGroup,
      ecoGroup: ecoGroup ?? this.ecoGroup,
      window: clearWindow ? null : (window ?? this.window),
    );
  }

  /// Number of predicates that differ from their "show everything" default.
  /// Used by both filter sheets to show a badge like "Filters (2)".
  /// Each tag category with a selection counts as one predicate.
  int get activeFilterCount {
    int count = tags.byCategory.length;
    if (reviewedFilter != ReviewedFilter.all) count++;
    if (phases.isNotEmpty) count++;
    if (dateFrom != null) count++;
    if (dateTo != null) count++;
    if (ecoSuperGroup.isNotEmpty) count++;
    if (window != null) count++;
    return count;
  }

  /// `true` when every field is at its default "show all" value.
  bool get isDefault =>
      tags.isEmpty &&
      reviewedFilter == ReviewedFilter.all &&
      phases.isEmpty &&
      dateFrom == null &&
      dateTo == null &&
      ecoSuperGroup.isEmpty &&
      window == null;

  @override
  bool operator ==(Object other) =>
      other is BlunderCommonCriteria &&
      _sameItems(other.tags, tags) &&
      other.reviewedFilter == reviewedFilter &&
      _sameItems(other.phases, phases) &&
      other.dateFrom == dateFrom &&
      other.dateTo == dateTo &&
      other.ecoSuperGroup == ecoSuperGroup &&
      other.ecoGroup == ecoGroup &&
      other.window == window;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(tags),
    reviewedFilter,
    Object.hashAllUnordered(phases),
    dateFrom,
    dateTo,
    ecoSuperGroup,
    ecoGroup,
    window,
  );
}

/// Whether [a] and [b] hold the same elements, regardless of order.
bool _sameItems<T>(Set<T> a, Set<T> b) =>
    a.length == b.length && a.containsAll(b);
