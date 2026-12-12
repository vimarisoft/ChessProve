// domain/entities/blunder_entities.dart

import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/game_move_annotation.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerSortOrder
// ─────────────────────────────────────────────────────────────────────────────

/// Defines the ordering strategy for blunder trainer sessions.
///
/// Used as a parameter in both the DAO ([getErrorMovesForTraining]) and the
/// repository layer to select between random position sampling and
/// difficulty-based ordering.
///
/// ## SQL mapping
///
/// - [random]       → `ORDER BY RANDOM()`
/// - [byDifficulty] → `ORDER BY fail_ratio DESC`
///   Positions never seen in training have `fail_ratio = 0.0` (the column
///   default) and therefore sort last, appearing after all previously
///   attempted positions.
enum BlunderTrainerSortOrder {
  /// Positions are returned in a random order each session, minimizing
  /// inter-session repetition. This is the default trainer behavior.
  random,

  /// Positions are ordered by descending [GameMoveAnnotation.failRatio],
  /// surfacing the most persistently difficult positions first.
  /// Positions never seen in training (failRatio == 0.0) sort last.
  byDifficulty,
}

// ─────────────────────────────────────────────────────────────────────────────
// ReviewedFilter
// ─────────────────────────────────────────────────────────────────────────────

/// Filter on the reviewed/seen status of a position.
///
/// Used by both the blunder review list and the blunder trainer session
/// setup. [newOnly] is distinct from [unreviewedOnly]: a position can have
/// been shown in the trainer (`timesSeen > 0`) without being explicitly
/// marked as reviewed on the review screen.
enum ReviewedFilter {
  /// No filter — every reviewed/seen status is included.
  all,

  /// Only positions explicitly marked as reviewed (`reviewed = true`).
  reviewedOnly,

  /// Only positions not yet marked as reviewed (`reviewed = false`).
  unreviewedOnly,

  /// Only positions never shown in a trainer session (`timesSeen = 0`).
  newOnly,
}

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerCriteria
// ─────────────────────────────────────────────────────────────────────────────

/// Filter settings chosen in [BlunderTrainerCriteriaSheet] before a training
/// session starts.
///
/// Wraps [BlunderCommonCriteria] — the predicates shared with the blunder
/// review list — plus two settings that only make sense for a training
/// session: [sortOrder] (which determines *which* positions get selected
/// within the query's `LIMIT`, not just how an already-loaded list is
/// displayed) and [errorCount] (session size, not a filter predicate).
///
/// Plain class rather than Freezed, matching [BlunderCommonCriteria] and for
/// the same reason: nested date-clearing on [common] needs to distinguish
/// "unchanged" from "set to null".
class BlunderTrainerCriteria {
  /// Shared filter predicates (classification tags, reviewed, phase, date,
  /// ECO). Defaults to [ReviewedFilter.unreviewedOnly] so a fresh session
  /// focuses on positions not yet studied.
  final BlunderCommonCriteria common;

  /// Ordering strategy for the position pool.
  final BlunderTrainerSortOrder sortOrder;

  /// Number of error positions to fetch. The session mixes this many errors
  /// 1:1 with correct moves, so the total batch size is double this value.
  final int errorCount;

  const BlunderTrainerCriteria({
    this.common = const BlunderCommonCriteria(
      reviewedFilter: ReviewedFilter.unreviewedOnly,
    ),
    this.sortOrder = BlunderTrainerSortOrder.random,
    this.errorCount = 5,
  });

  BlunderTrainerCriteria copyWith({
    BlunderCommonCriteria? common,
    BlunderTrainerSortOrder? sortOrder,
    int? errorCount,
  }) {
    return BlunderTrainerCriteria(
      common: common ?? this.common,
      sortOrder: sortOrder ?? this.sortOrder,
      errorCount: errorCount ?? this.errorCount,
    );
  }
}
