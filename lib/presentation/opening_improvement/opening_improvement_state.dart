// presentation/opening_improvement/opening_improvement_state.dart

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:chess_prove/domain/entities/opening_improvement_move.dart';

part 'opening_improvement_state.freezed.dart';

enum OpeningImprovementStatus { initial, loading, loadingMore, ready, error }

enum OpeningImprovementSort { byMargin, byOccurrences }

/// ## Filter model
///
/// Filters are applied in batch when the user presses "Apply" in the
/// bottom sheet.  Active filter fields:
///
/// - [speed]          — Lichess time control key ('', 'bullet', 'blitz', …)
/// - [ecoSuperGroup]  — broad category key ('semi_open', 'open', …) or ''
/// - [ecoGroup]       — opening family code ('B20', 'C60', …) or ''
/// - [minOccurrences] — minimum matches played
/// - [userColor]      — side of the user ('white', 'black', '' (no filter))
///
///
/// [ecoGroup] is only meaningful when [ecoSuperGroup] is also set; the
/// notifier clears [ecoGroup] automatically when [ecoSuperGroup] changes.
///
/// ## Active filter count
///
/// [activeFilterCount] drives the badge on the AppBar filter icon so the
/// user can see at a glance how many filters are active.
@freezed
abstract class OpeningFilterSettings with _$OpeningFilterSettings {
  const factory OpeningFilterSettings({
    @Default(OpeningImprovementSort.byMargin) OpeningImprovementSort sort,
    @Default('') String speed,
    @Default('') String ecoSuperGroup,
    @Default('') String ecoGroup,
    @Default(1) int minOccurrences,
    @Default('') String userColor,
  }) = _OpeningFilterSettings;
  const OpeningFilterSettings._();

  /// Number of active filters (sort is always set so it does not count).
  /// Drives the numeric badge on the AppBar filter icon.
  int get activeFilterCount {
    int count = 0;
    if (speed.isNotEmpty) count++;
    if (ecoSuperGroup.isNotEmpty) count++;
    if (ecoGroup.isNotEmpty) count++;
    if (minOccurrences > 1) count++;
    if (userColor.isNotEmpty) count++;
    return count;
  }
}

/// Immutable state for the Opening Improvement screen.
///
@freezed
abstract class OpeningImprovementState with _$OpeningImprovementState {
  const factory OpeningImprovementState({
    @Default(OpeningImprovementStatus.initial) OpeningImprovementStatus status,
    @Default([]) List<OpeningImprovementMove> items,
    @Default(OpeningFilterSettings()) OpeningFilterSettings filters,

    @Default(true) bool hasMore,
    @Default(null) String? errorMessage,
  }) = _OpeningImprovementState;
  const OpeningImprovementState._();
  // ── Convenience getters ───────────────────────────────────────────────────

  bool get isLoading => status == OpeningImprovementStatus.loading;
  bool get isLoadingMore => status == OpeningImprovementStatus.loadingMore;
}
