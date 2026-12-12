import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'engine_enabled_provider.g.dart';

//KeepAlive to avoid changing to false when no board is displayed.
@Riverpod(keepAlive: true)
class EngineEnabled extends _$EngineEnabled {
  @override
  bool build() => false;
  void toggle() => state = !state;
  void disable() => state = false;
  void enable() => state = true;
}
