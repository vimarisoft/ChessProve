import 'package:drift/drift.dart';

/// Tracks the user's personal training history for each opening position.
///
/// Keyed by [fen] only — statistics are accumulated regardless of the move
/// sequence used to reach the position (transposition-agnostic).
///
/// [timesSeen]    — how many times this position appeared during training.
/// [timesCorrect] — how many times the user played one of the "correct" moves
///                  (i.e. within the top [kCorrectMovesCount] by win%).
@DataClassName('OpeningPositionAnnotationDTO')
class OpeningPositionAnnotations extends Table {
  /// The position FEN. Primary key.
  TextColumn get fen => text()();

  /// Total number of times this position has been shown during training.
  IntColumn get timesSeen => integer().withDefault(const Constant(0))();

  /// Number of times the user chose a correct move from this position.
  IntColumn get timesCorrect => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {fen};
}
