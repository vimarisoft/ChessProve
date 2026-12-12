import 'package:freezed_annotation/freezed_annotation.dart';

part 'player_analysis.freezed.dart';
part 'player_analysis.g.dart';

@freezed
abstract class PlayerAnalysis with _$PlayerAnalysis {
  const factory PlayerAnalysis({
    @JsonKey(name: 'inaccuracy') int? inaccuracy,
    @JsonKey(name: 'mistake') int? mistake,
    @JsonKey(name: 'blunder') int? blunder,
    @JsonKey(name: 'acpl') int? acpl,
    double? accuracy,
  }) = _PlayerAnalysis;

  factory PlayerAnalysis.fromJson(Map<String, dynamic> json) =>
      _$PlayerAnalysisFromJson(json);
}
