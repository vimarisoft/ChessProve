// presentation/shared/widgets/static_chess_board_widget.dart

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

/// A lightweight, always-read-only chess board.
///
/// Wraps chessground's [StaticChessboard]. Unlike [ChessBoardWidget], this
/// widget never allocates a [ChessboardController] and can never become
/// interactive during its lifetime — use it only for previews that are shown
/// many times at once (list rows, thumbnails), where paying for a controller
/// per instance would be wasteful. Use [ChessBoardWidget] for any board that
/// is, or might later become, interactive — including boards that are only
/// *momentarily* frozen (e.g. while a feedback banner is shown), since those
/// still need a controller to transition back to interactive smoothly.
///
/// Sizing follows the same rule as [ChessBoardWidget]: a finite parent
/// constraint is used as-is (square board); otherwise the board falls back
/// to screen width × [sizeFactor].
class StaticChessBoardWidget extends StatelessWidget {
  final double sizeFactor;
  final String fen;
  final Side orientation;

  const StaticChessBoardWidget({
    required this.fen,
    required this.orientation,
    this.sizeFactor = 0.9,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSize =
            constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width * sizeFactor;
        return Align(
          alignment: Alignment.topCenter,
          child: StaticChessboard(
            size: boardSize,
            orientation: orientation,
            fen: fen,
            settings: StaticChessboardSettings.fromBoardSettings(
              const ChessboardSettings(),
            ),
          ),
        );
      },
    );
  }
}
