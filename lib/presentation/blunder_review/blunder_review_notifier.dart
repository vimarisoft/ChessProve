// presentation/blunder_review/blunder_review_notifier.dart

import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/presentation/providers/reviewed_moves_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../domain/entities/game_move.dart';

import '../../../data/repositories/database_repository_provider.dart';

import '../../../domain/entities/blunder_review_filter.dart';
part 'blunder_review_notifier.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderReviewState
// ─────────────────────────────────────────────────────────────────────────────

/// Loading lifecycle for the blunder master list.
enum BlunderListStatus { loading, ready, error }

/// Full state snapshot for the blunder review screen.
///
/// [allItems] holds the complete list loaded from the repository.
/// [filteredItems] is the subset derived by applying [filter] to [allItems]
/// (and sorting according to [filter.sort]). Keeping both lists in state
/// avoids re-querying the database every time the user adjusts a filter
/// control.
///

class BlunderReviewState {
  /// Complete list of blunder/opportunity moves loaded from the repository,
  /// before any filter or sort is applied.
  final List<GameMove> allItems;

  /// Subset of [allItems] after applying [filter] (predicates + sort order).
  final List<GameMove> filteredItems;

  /// Current filter and sort settings.
  final BlunderReviewFilter filter;

  /// Current loading lifecycle status.
  final BlunderListStatus status;

  /// Human-readable description of the last error. Non-null only when
  /// [status] == [BlunderListStatus.error].
  final String? errorMessage;

  const BlunderReviewState({
    required this.allItems,
    required this.filteredItems,
    required this.filter,
    required this.status,

    this.errorMessage,
  });

  bool get isLoading => status == BlunderListStatus.loading;
  bool get hasError => status == BlunderListStatus.error;

  BlunderReviewState copyWith({
    List<GameMove>? allItems,
    List<GameMove>? filteredItems,
    BlunderReviewFilter? filter,
    BlunderListStatus? status,

    String? errorMessage,
    bool clearError = false,
  }) {
    return BlunderReviewState(
      allItems: allItems ?? this.allItems,
      filteredItems: filteredItems ?? this.filteredItems,
      filter: filter ?? this.filter,
      status: status ?? this.status,

      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// BlunderReviewNotifier
// ─────────────────────────────────────────────────────────────────────────────

/// Riverpod notifier that owns all state for the blunder review master list.
///
/// ## Responsibilities
///
/// - Loading blunder and missed-opportunity [GameMove] records from the
///   repository via [loadItems].
/// - Applying the active [BlunderReviewFilter] (type, reviewed status, date
///   range, ECO opening, hanging-piece subtype) and sort order to produce
///   [BlunderReviewState.filteredItems].
/// - Exposing [applyFilter], which re-derives the list without a database
///   reload.
///
/// ## In-memory filtering
///
/// All filtering and sorting is done in memory on the full [allItems] list.
/// This is intentional for the current scale of data (hundreds of moves) and
/// allows the filter sheet to preview results instantly. A future migration to
/// paginated, repository-level queries is tracked as technical debt and would
/// replace [_applyFilterAndSort] with SQL predicates and a cursor-based
/// pagination strategy, keeping this notifier's public API unchanged.
///
/// ## Code generation
///
/// This file uses `riverpod_annotation`. Run `flutter pub run build_runner build`
/// after any change to the `@riverpod` annotation or the class signature.
@riverpod
class BlunderReviewNotifier extends _$BlunderReviewNotifier {
  @override
  BlunderReviewState build() {
    // Keeps the reviewed-keys stream subscribed while this state lives, so
    // applyFilter can read its latest value synchronously.
    ref.listen(reviewedMoveKeysProvider, (_, _) {});
    // Kick off the initial data load immediately after the notifier is created.
    Future.microtask(loadItems);
    return BlunderReviewState(
      allItems: const [],
      filteredItems: const [],
      filter: const BlunderReviewFilter(),
      status: BlunderListStatus.loading,
    );
  }

  // ── Data loading ───────────────────────────────────────────────────────────

  /// Fetches all blunder and missed-opportunity moves from the repository and
  /// populates [BlunderReviewState.allItems].
  ///
  /// On success the current [filter] is re-applied to the freshly loaded list
  /// so the UI reflects any filter settings that were active before the reload.
  ///
  /// On failure [BlunderReviewState.errorMessage] is set and [status]
  /// transitions to [BlunderListStatus.error]; the previous [allItems] is
  /// discarded.
  Future<void> loadItems() async {
    state = state.copyWith(status: BlunderListStatus.loading, clearError: true);
    try {
      final repo = ref.read(databaseRepositoryProvider);
      final moves = await repo.getBlunderAndOpportunityMoves();
      final reviewed = {
        for (final move in moves)
          if (move.gameMoveAnnotation?.reviewed == true) move.key,
      };
      final filteredItems = _applyFilterAndSort(moves, state.filter, reviewed);
      state = state.copyWith(
        allItems: moves,
        filteredItems: filteredItems,
        status: BlunderListStatus.ready,
      );
    } catch (e) {
      state = state.copyWith(
        status: BlunderListStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  // ── Filter application ─────────────────────────────────────────────────────

  /// Replaces the active filter with [newFilter] and immediately re-derives
  /// [BlunderReviewState.filteredItems] from [BlunderReviewState.allItems].
  ///
  /// Called by [BlunderFilterSheet] when the user taps "Apply". The sheet
  /// operates on a local draft copy of the filter so partial changes are never
  /// applied to the live list until confirmed.
  void applyFilter(BlunderReviewFilter newFilter) {
    final reviewed =
        ref.read(reviewedMoveKeysProvider).value ?? const <GameMoveKey>{};
    state = state.copyWith(
      filter: newFilter,
      filteredItems: _applyFilterAndSort(state.allItems, newFilter, reviewed),
    );
  }

  /// Applies all predicates in [filter] to [items] and returns the sorted
  /// result as a new list.
  ///
  /// The operation is purely functional: neither [items] nor [filter] are
  /// mutated. A new [List] is always returned so that Riverpod can detect the
  /// state change via reference inequality.
  ///
  /// The reviewed predicate reads [reviewedKeys], a snapshot taken when the
  /// filter is applied. Marking a move afterwards does not re-filter, so it
  /// stays in the list until the next filter change or reload./
  ///
  /// ## Filter predicates (applied in order)
  ///
  /// 1. **Classification tags**
  /// 2. **Reviewed status** — see [ReviewedFilter]; `newOnly` uses
  ///    `timesSeen == 0` on the annotation.
  /// 3. **Game phase** — when [BlunderCommonCriteria.phases] is non-empty,
  ///    moves whose [GameMove.phase] is not in the set are excluded. Moves
  ///    with a null `phase` (legacy data, imported before the field existed)
  ///    always pass, the same way moves with no date or no opening data
  ///    aren't silently hidden by those filters.
  /// 4. **Date from** / 6. **Date to** — excludes moves from games played
  ///    outside the range.
  /// 5. **ECO** — excludes moves whose opening ECO code does not start with
  ///    the selected super-group prefix (and optionally sub-group prefix).
  ///
  /// ## Sort order
  ///
  /// After filtering, sorted according to [BlunderReviewFilter.sort] — see
  /// [BlunderReviewSortOrder].
  static List<GameMove> _applyFilterAndSort(
    List<GameMove> items,
    BlunderReviewFilter filter,
    Set<GameMoveKey> reviewedKeys,
  ) {
    final common = filter.common;

    // ── 1. Filter ────────────────────────────────────────────────────────────
    final filtered = items.where((m) {
      final annotation = m.gameMoveAnnotation;

      // Classification tags (OR within a category, AND across categories).
      if (!common.tags.matches(annotation?.tags ?? const {})) return false;
      // ── Reviewed status predicate ────────────────────────────────────────
      final passesReviewed = switch (common.reviewedFilter) {
        ReviewedFilter.all => true,
        ReviewedFilter.reviewedOnly => reviewedKeys.contains(m.key),
        ReviewedFilter.unreviewedOnly => !reviewedKeys.contains(m.key),
        ReviewedFilter.newOnly => (annotation?.timesSeen ?? 0) == 0,
      };
      if (!passesReviewed) return false;

      // ── Game phase predicate ─────────────────────────────────────────────
      // A null phase (legacy data) always passes — hiding it silently would
      // be surprising, same rule already applied to date and ECO below.
      if (common.phases.isNotEmpty &&
          m.phase != null &&
          !common.phases.contains(m.phase)) {
        return false;
      }

      // ── Date predicates ──────────────────────────────────────────────────
      final createdAt = m.game?.createdAt;
      if (createdAt != null) {
        final gameDate = DateTime.fromMillisecondsSinceEpoch(createdAt);

        if (common.dateFrom != null) {
          final from = DateTime(
            common.dateFrom!.year,
            common.dateFrom!.month,
            common.dateFrom!.day,
          );
          if (gameDate.isBefore(from)) return false;
        }

        if (common.dateTo != null) {
          final toExclusive = DateTime(
            common.dateTo!.year,
            common.dateTo!.month,
            common.dateTo!.day,
          ).add(const Duration(days: 1));
          if (!gameDate.isBefore(toExclusive)) return false;
        }
      }

      // ── ECO predicate ────────────────────────────────────────────────────
      if (common.ecoSuperGroup.isNotEmpty) {
        final eco = m.game?.opening?.eco;
        if (eco != null) {
          if (!eco.startsWith(common.ecoSuperGroup)) return false;
          if (common.ecoGroup.isNotEmpty && !eco.startsWith(common.ecoGroup)) {
            return false;
          }
        }
      }

      return true;
    }).toList();

    // ── 2. Sort ──────────────────────────────────────────────────────────────
    switch (filter.sort) {
      case BlunderReviewSortOrder.byLossDesc:
        filtered.sort((a, b) => b.evalLoss.compareTo(a.evalLoss));

      case BlunderReviewSortOrder.byDateDesc:
        filtered.sort((a, b) {
          final ca = a.game?.createdAt;
          final cb = b.game?.createdAt;
          if (ca == null && cb == null) return 0;
          if (ca == null) return 1;
          if (cb == null) return -1;
          return cb.compareTo(ca);
        });

      case BlunderReviewSortOrder.byDateAsc:
        filtered.sort((a, b) {
          final ca = a.game?.createdAt;
          final cb = b.game?.createdAt;
          if (ca == null && cb == null) return 0;
          if (ca == null) return 1;
          if (cb == null) return -1;
          return ca.compareTo(cb);
        });
    }

    return filtered;
  }
}
