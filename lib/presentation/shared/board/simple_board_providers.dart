import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../domain/entities/game.dart';

part 'simple_board_providers.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Existing simple providers (unchanged)
// ─────────────────────────────────────────────────────────────────────────────

@riverpod
class BoardOrientation extends _$BoardOrientation {
  @override
  bool build(Game? game) {
    if (game != null && game.annotation != null) {
      return game.annotation!.userIsWhite;
    }
    return true;
  }

  void toggle() => state = !state;
}
