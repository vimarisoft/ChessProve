// presentation/blunder/active_blunder_board_key_provider.dart

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'blunder_arrows_visibility.g.dart';

@riverpod
class BlunderArrowsVisibility extends _$BlunderArrowsVisibility {
  @override
  bool build() => true;

  void toggle() => state = !state;
  void off() => state = false;
}
