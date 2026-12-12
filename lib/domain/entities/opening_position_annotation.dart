/// Domain entity that holds the user's personal training statistics
/// for a single opening position (identified by FEN).
class OpeningPositionAnnotation {
  final String fen;
  final int timesSeen;
  final int timesCorrect;

  const OpeningPositionAnnotation({
    required this.fen,
    required this.timesSeen,
    required this.timesCorrect,
  });

  /// Percentage of correct answers, or null if the position has never been seen.
  double? get correctPct => timesSeen == 0 ? null : timesCorrect / timesSeen;

  OpeningPositionAnnotation copyWith({int? timesSeen, int? timesCorrect}) =>
      OpeningPositionAnnotation(
        fen: fen,
        timesSeen: timesSeen ?? this.timesSeen,
        timesCorrect: timesCorrect ?? this.timesCorrect,
      );
}
