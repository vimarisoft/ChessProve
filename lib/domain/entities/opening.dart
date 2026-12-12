import 'package:freezed_annotation/freezed_annotation.dart';

part 'opening.freezed.dart';
part 'opening.g.dart';

@freezed
abstract class Opening with _$Opening {
  const factory Opening({
    required String eco,
    required String name,
    required int ply,
  }) = _Opening;

  factory Opening.fromJson(Map<String, dynamic> json) =>
      _$OpeningFromJson(json);
}
