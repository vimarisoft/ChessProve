// presentation/opening_improvement/opening_improvement_notifier.dart

import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part "opening_improvement_notifier.g.dart";

/// Manages state for the Opening Improvement screen.
///
/// ## Filter lifecycle
///
/// Filters are edited in a bottom sheet and applied in batch via [applyFilters].
/// Until the user taps "Apply", changes in the sheet do NOT affect the list.
/// The sheet works with local draft state ([_draftSort], [_draftSpeed], etc.)
/// managed by the sheet's own StatefulWidget — the notifier only receives the
/// final values when "Apply" is tapped.
///
/// ## Pagination
///
/// Classic LIMIT/OFFSET. [hasMore] is set to false when the last page
/// returns fewer than 30 records.
@riverpod
class OpeningImprovementNotifier extends _$OpeningImprovementNotifier {
  static const _pageSize = 30;
  int _currentPage = 0;

  @override
  OpeningImprovementState build() {
    Future.microtask(() => _loadFirstPage());
    return const OpeningImprovementState();
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Applies all filters and sort from the bottom sheet in one atomic update.
  ///
  /// Called when the user taps "Apply".  Reloads from page 0.
  /// [ecoGroup] is automatically cleared when [ecoSuperGroup] is empty so
  /// the state is always consistent.
  Future<void> applyFilters({
    required OpeningFilterSettings openingFilterSettings,
  }) async {
    // Clear ecoGroup when ecoSuperGroup is removed — a group without its
    // super-group is meaningless and would produce an empty result set.
    final resolvedEcoGroup = openingFilterSettings.ecoSuperGroup.isEmpty
        ? ''
        : openingFilterSettings.ecoGroup;

    state = state.copyWith(
      filters: state.filters.copyWith(
        sort: openingFilterSettings.sort,
        speed: openingFilterSettings.speed,
        ecoSuperGroup: openingFilterSettings.ecoSuperGroup,
        ecoGroup: resolvedEcoGroup,
        minOccurrences: openingFilterSettings.minOccurrences,
        userColor: openingFilterSettings.userColor,
      ),
    );
    await _loadFirstPage();
  }

  /// Loads the next page when the user scrolls near the bottom of the list.
  Future<void> loadNextPage() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    await _loadPage(page: _currentPage, isFirstPage: false);
  }

  Future<void> retry() => _loadFirstPage();

  // ── Internals ──────────────────────────────────────────────────────────────

  Future<void> _loadFirstPage() async {
    _currentPage = 0;
    state = state.copyWith(
      status: OpeningImprovementStatus.loading,
      items: [],
      hasMore: true,
      errorMessage: null,
    );
    await _loadPage(page: 0, isFirstPage: true);
  }

  Future<void> _loadPage({required int page, required bool isFirstPage}) async {
    if (!isFirstPage) {
      state = state.copyWith(status: OpeningImprovementStatus.loadingMore);
    }

    try {
      final repo = ref.read(databaseRepositoryProvider);
      final newItems = await repo.getImprovementMoves(
        speed: state.filters.speed,
        sortByOccurrences:
            state.filters.sort == OpeningImprovementSort.byOccurrences,
        page: page,
        ecoSuperGroup: state.filters.ecoSuperGroup,
        ecoGroup: state.filters.ecoGroup,
        minOccurrences: state.filters.minOccurrences,
        userColor: state.filters.userColor,
      );

      final hasMore = newItems.length == _pageSize;
      _currentPage = page + 1;

      state = state.copyWith(
        status: OpeningImprovementStatus.ready,
        items: isFirstPage ? newItems : [...state.items, ...newItems],
        hasMore: hasMore,
      );
    } catch (e) {
      state = state.copyWith(
        status: OpeningImprovementStatus.error,
        errorMessage: e.toString(),
      );
    }
  }
}
