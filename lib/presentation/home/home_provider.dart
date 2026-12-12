import 'package:chess_prove/domain/entities/home_action.dart';
import 'package:chess_prove/domain/use_cases/games/providers/get_home_actions_use_case_provider.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'home_provider.g.dart';

/// Actions shown on the home screen. The screen invalidates it when the
/// user comes back from another screen.
@riverpod
Future<List<HomeAction>> homeActions(Ref ref) {
  return ref.watch(getHomeActionsUseCaseProvider).call();
}
