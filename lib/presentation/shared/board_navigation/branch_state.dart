import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../domain/entities/game_move.dart';

part 'branch_state.freezed.dart';

/// The state of a user‑created free‑exploration branch diverging from the
/// main game line.
///
/// Contains the index in the main line where the user deviated, the synthetic
/// move list built while exploring. This object is kept separate from the
/// navigation state so that the pure logic in [NavigationLogic] can operate
/// on it independently.
@freezed
abstract class BranchState with _$BranchState {
  const factory BranchState({
    /// The [browseIndex] value at which the user diverged from the game line.
    ///
    /// `null` when not in exploration mode.
    @Default(null) int? branchIndex,

    /// Synthetic move list built during free exploration.
    ///
    /// Contains the original game moves up to [explorationBranchIndex] followed
    /// by the moves the user has played freely. Empty when not exploring.
    ///
    /// The [MoveNavigatorWidget] is fed this list (instead of [moves]) while in
    /// [BlunderScreenPhase.exploration] so the navigator reflects the branch.
    @Default([]) List<GameMove> branchMoves,
  }) = _BranchState;

  const BranchState._();

  bool get isActive => branchMoves.isNotEmpty;
}
