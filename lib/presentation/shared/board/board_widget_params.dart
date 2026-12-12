// presentation/shared/board/board_widget_params.dart

import 'package:flutter/foundation.dart' show immutable;
import 'package:chess_prove/domain/entities/game_move.dart';

/// Everything a board-rendering widget needs to know about the position it
/// should currently display, decoupled from any specific chessboard
/// rendering package.
///
/// This is the single hand-off point between the application layer (domain
/// state, notifiers) and the presentation widget that renders a chessboard.
/// Every board-owning notifier in the app produces one of these — either
/// directly or by implementing `ExplorationBoardController` — instead of
/// constructing package-specific types (e.g. chessground's `GameData`)
/// itself. This keeps knowledge of the underlying rendering package
/// confined to a single widget, so swapping it out later only requires
/// changing that one place.
///
/// All positions in this application are standard chess (no variants), so
/// legal moves, side to move, and check state are always fully derivable
/// from [fen] alone — there is deliberately no `validMoves` or `sideToMove`
/// field here; the rendering widget computes them itself whenever
/// [interactive] is true.
@immutable
class BoardWidgetParams {
  /// FEN of the position to display. This is the FEN used both to render
  /// the board and — when [interactive] is true — to compute legal moves,
  /// side to move, and check state.
  ///
  /// If a screen needs the user to interact with moves for a side other
  /// than the one that would naturally follow from the displayed position
  /// (e.g. guessing an opponent's reply while it is nominally the player's
  /// turn), it should turn the active-color field of the position around
  /// before passing it here — the board looks identical either way, since a
  /// chess board never visually indicates whose turn it is on its own.
  final String fen;

  /// Whether the board should currently accept moves at all. When `false`,
  /// the board is displayed but frozen — no side can move, regardless of
  /// what [fen] would otherwise allow.
  final bool interactive;

  final bool showAnnotations;

  /// The last move played, used to highlight its origin and destination
  /// squares. Null when there is no previous move to highlight (e.g. the
  /// initial position).
  final GameMove? lastMove;

  const BoardWidgetParams({
    required this.fen,
    required this.interactive,
    this.showAnnotations = true,
    this.lastMove,
  });
}
