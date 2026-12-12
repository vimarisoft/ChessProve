// ignore_for_file: avoid_public_notifier_properties

/// Global state for Lichess game import progress.
///
/// This provider is watched by the root [_ImportProgressListener] widget in
/// [main.dart] to display a persistent SnackBar showing import progress,
/// success, or error messages. The [SyncGames] notifier updates it via
/// callbacks as the use case processes each game.
///
/// ## Why keepAlive: true
///
/// Both this provider and [SyncGames] must survive navigation. If this
/// provider is disposed when the user leaves the Games screen, the callbacks
/// inside the in-flight [SyncGames.sync] call write to a dead notifier —
/// the writes are silently lost and the import appears to stop mid-way with
/// no error or completion message.
///
/// ## Why retry: null
///
/// Riverpod 3 automatically retries providers that throw during [build].
/// [build] here always succeeds (returns the idle state), but setting
/// retry: null makes that explicit and prevents any future change from
/// accidentally enabling retries on a stateful side-effect notifier.
library;

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:intl/intl.dart';
import 'package:chess_prove/core/config/feature_flags.dart';
import 'package:chess_prove/presentation/shared/l10n.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'import_progress_provider.g.dart';

// ---------------------------------------------------------------------------
// ImportStatus
// ---------------------------------------------------------------------------

/// Represents the current status of an ongoing Lichess import operation.
enum ImportStatus {
  /// No import is currently running.
  idle,

  /// Import is actively fetching and saving games.
  loading,

  /// Import finished successfully.
  completed,

  /// Import failed with an error.
  error,
}

// ---------------------------------------------------------------------------
// ImportProgressState
// ---------------------------------------------------------------------------

/// Immutable snapshot of the current import progress.
///
/// All fields default to their idle values. Use [copyWith] for partial updates
/// and [reset] to return to the initial idle state.
@immutable
class ImportProgressState {
  const ImportProgressState({
    this.status = ImportStatus.idle,
    this.importedCount = 0,
    this.totalCount = 0,
    this.openingImportedCount = 0,
    this.openingTotalCount = 0,
    this.firstGameDate,
    this.lastGameDate,
    this.errorMessage,
    this.statusMessage,
  });

  /// Current phase of the import lifecycle.
  final ImportStatus status;

  /// Number of games saved so far in the current batch.
  final int importedCount;

  /// Total number of games to save in the current batch.
  final int totalCount;

  /// Number of games with opening stats processed
  final int openingImportedCount;

  /// Total number of games to process opening stats in the current batch.
  final int openingTotalCount;

  /// Creation date of the oldest game in the completed batch.
  final DateTime? firstGameDate;

  /// Creation date of the newest game in the completed batch.
  final DateTime? lastGameDate;

  /// Human-readable error description when [status] is [ImportStatus.error].
  final String? errorMessage;

  /// Short label shown inside the progress SnackBar while [status] is
  /// [ImportStatus.loading].
  final String? statusMessage;

  /// Returns a new [ImportProgressState] with the given fields replaced.
  ImportProgressState copyWith({
    ImportStatus? status,
    int? importedCount,
    int? totalCount,
    int? openingImportedCount,
    int? openingTotalCount,
    DateTime? firstGameDate,
    DateTime? lastGameDate,
    String? errorMessage,
    String? statusMessage,
  }) {
    return ImportProgressState(
      status: status ?? this.status,
      importedCount: importedCount ?? this.importedCount,
      totalCount: totalCount ?? this.totalCount,
      openingImportedCount: openingImportedCount ?? this.openingImportedCount,
      openingTotalCount: openingTotalCount ?? this.openingTotalCount,
      firstGameDate: firstGameDate ?? this.firstGameDate,
      lastGameDate: lastGameDate ?? this.lastGameDate,
      errorMessage: errorMessage ?? this.errorMessage,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }

  /// Returns a fresh [ImportProgressState] with all fields at their defaults.
  ImportProgressState reset() => const ImportProgressState();
}

// ---------------------------------------------------------------------------
// ImportProgress notifier
// ---------------------------------------------------------------------------

/// Manages the global state of Lichess game imports.
///
/// Kept alive for the entire app session ([keepAlive: true]) so that progress
/// updates from [SyncGames.sync] are never lost due to navigation. The root
/// [_ImportProgressListener] widget in [main.dart] watches this provider and
/// translates state transitions into SnackBar messages.
@Riverpod(keepAlive: true)
class ImportProgress extends _$ImportProgress {
  @override
  ImportProgressState build() => const ImportProgressState();

  /// Transitions to [ImportStatus.loading] with a message indicating that the
  /// API request has been sent and the response is being awaited.
  void startIndexing() {
    state = ImportProgressState(
      status: ImportStatus.loading,
      statusMessage: currentL10n().importFetchingList,
    );
  }

  /// Transitions to [ImportStatus.loading] once the total number of games to
  /// import is known, resetting the progress counter to zero.
  void startImport(int total) {
    state = ImportProgressState(
      status: ImportStatus.loading,
      totalCount: total,
      importedCount: 0,
      statusMessage: currentL10n().importingGames(0, total),
    );
  }

  /// Updates the saved-game counter after each individual game is persisted.
  void updateImported(int count) {
    state = state.copyWith(
      status: ImportStatus.loading,
      importedCount: count,
      statusMessage: currentL10n().importingGames(count, state.totalCount),
    );
  }

  /// Transitions to [ImportStatus.completed] with the date range of the
  /// imported batch.
  ///
  /// [first] is the creation date of the oldest game in the batch;
  /// [last] is the creation date of the newest.
  void complete({DateTime? first, DateTime? last}) {
    final message = kOpeningsEnabled
        ? currentL10n().importedGamesAnalyzingOpenings(
            state.importedCount,
            _datesString(first, last),
          )
        : currentL10n().importedGames(
            state.importedCount,
            _datesString(first, last),
          );
    state = state.copyWith(
      status: ImportStatus.loading,
      firstGameDate: first,
      lastGameDate: last,
      statusMessage: message,
    );
  }

  /// Transitions to [ImportStatus.loading] for stats
  void startStatsImport(int total) {
    state = state.copyWith(
      status: ImportStatus.loading,
      openingTotalCount: total,
      openingImportedCount: 1,
      statusMessage: currentL10n().analyzingOpenings(1, total),
    );
  }

  /// Updates the saved-game counter after each individual game is persisted.
  void updateStatsImported(int count) {
    state = state.copyWith(
      status: ImportStatus.loading,
      openingImportedCount: count,
      statusMessage: currentL10n().analyzingOpenings(
        count,
        state.openingTotalCount,
      ),
    );
  }

  //after stats, show the global complete for games
  void completeStats() {
    final message =
        '${currentL10n().importedGames(state.importedCount, _datesString(state.firstGameDate, state.lastGameDate))} ${currentL10n().openingsAnalyzedIn(state.openingTotalCount)}';

    state = state.copyWith(
      status: ImportStatus.completed,
      statusMessage: message,
    );
  }

  /// Transitions to [ImportStatus.error] with the localized text of [error].

  void fail(Object error) {
    state = ImportProgressState(
      status: ImportStatus.error,
      errorMessage: errorText(error, currentL10n()),

      statusMessage: null,
    );
  }

  /// Resets the notifier to [ImportStatus.idle], clearing all progress data.
  ///
  /// Called when the user dismisses the completion or error SnackBar.
  void reset() {
    state = state.reset();
  }

  String _datesString(DateTime? from, DateTime? to) {
    if (from == null && to == null) {
      return '';
    }
    final dateFormat = DateFormat('dd/MM/yyyy');
    final first = from != null ? dateFormat.format(from) : '?';
    final last = to != null ? dateFormat.format(to) : '?';
    return currentL10n().datesFromTo(first, last);
  }
}
