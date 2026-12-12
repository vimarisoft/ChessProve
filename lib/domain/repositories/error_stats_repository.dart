// domain/repositories/error_stats_repository.dart
//
// Abstract boundary between the domain layer and the data layer for the
// error-stats screen.
//
// ## Why a single composite method
//
// The screen always needs the same slice of data together: an overview, the
// per-category distributions and a weekly trend, all under the same filter.
// Exposing that as one `errorStats(criteria)` method keeps the screen free of
// DAO knowledge and hides the "which categories do we aggregate?" decision in
// the data layer, where it belongs.
//
// ## Return type
//
// `ErrorStats` is a domain entity; the data layer is responsible for the
// mapping from SQL rows to it (see `ErrorStatsRepositoryImpl`).

import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/error_stats.dart';

abstract class ErrorStatsRepository {
  /// Every error statistic under [criteria]: totals, per-category
  /// distributions and the weekly trend over the last `trendYears` years
  /// (implementation-defined, so the screen does not need to know the DB
  /// range).
  Future<ErrorStats> errorStats(BlunderCommonCriteria criteria);

  /// Total errors and per-tag counts under [criteria], honouring its window.
  /// Lighter than [errorStats]: no game counts and no weekly trend.
  Future<TagStats> tagStats(BlunderCommonCriteria criteria);
}
