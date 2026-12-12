import 'package:freezed_annotation/freezed_annotation.dart';

part 'division.freezed.dart';
part 'division.g.dart';

/// The three coarse stages Lichess splits a game into for review purposes.
enum GamePhase { opening, middle, end }

/// Marks the ply (half-move count) at which the middlegame and endgame begin,
/// as computed by Lichess when the game was analyzed.
///
/// Both fields are optional and dependent on each other: a game that never
/// leaves the opening has neither; a game that reaches the middlegame but
/// ends before simplifying to an endgame has only [middlePly].
@freezed
abstract class Division with _$Division {
  const factory Division({
    @JsonKey(name: 'middle') int? middlePly,
    @JsonKey(name: 'end') int? endPly,
  }) = _Division;
  const Division._();

  factory Division.fromJson(Map<String, dynamic> json) =>
      _$DivisionFromJson(json);

  /// Classifies [ply] (half-moves played so far, 1-based) into a phase.
  GamePhase phaseForPly(int ply) {
    if (middlePly == null || ply < middlePly!) return GamePhase.opening;
    if (endPly == null || ply < endPly!) return GamePhase.middle;
    return GamePhase.end;
  }
}
