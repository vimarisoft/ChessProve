import 'package:freezed_annotation/freezed_annotation.dart';

part 'clock.freezed.dart';
part 'clock.g.dart';

@freezed
abstract class Clock with _$Clock {
  const factory Clock({
    required int initial,
    required int increment,
    int? totalTime,
    int? clockTotalTime, //Total estimated time (initial + 40*increment)
  }) = _Clock;

  factory Clock.fromJson(Map<String, dynamic> json) => _$ClockFromJson(json);
}
