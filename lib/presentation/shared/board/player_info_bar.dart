// presentation/shared/board/player_info_bar.dart

import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/core/utils/chess_utils.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';
import 'package:chessground/chessground.dart' show PieceAssets, PieceSet;

/// Fixed height of [PlayerInfoBar], in logical pixels.
///
/// Exposed publicly (rather than kept private to this file) so layouts that
/// stack two [PlayerInfoBar]s next to a board — e.g.
/// `AdaptiveChessBoardDetailLayout` — can reserve the *exact* space these
/// bars will occupy instead of hardcoding their own copy of "32". A local
/// copy would silently drift as soon as the bar's content changes (adding
/// an icon, bumping the text style, …) and reopen the overflow it was
/// supposed to prevent.
///
/// The bar is forced to this height via a [SizedBox]; any visual change to
/// the content must fit inside it, or this constant must be raised.
const double kPlayerInfoBarHeight = 24.0;

/// Line-height multiplier applied to every [Text] rendered inside the bar.
///
/// Unicode/emoji glyphs (`⚖`, `⏱`, …) have taller ascender/descender metrics
/// than plain latin text at the same `fontSize`, so a `Text` that mixes them
/// grows its line box by ~2 px and blows past [kPlayerInfoBarHeight].
/// Pairing this with [StrutStyle.forceStrutHeight] pins the line box to
/// `fontSize * height` regardless of which glyphs are drawn.
const double _kLineHeight = 1.2;

const StrutStyle _kFixedStrut = StrutStyle(
  forceStrutHeight: true,
  height: _kLineHeight,
);

/// Side of each material piece image. The bar's content area is
/// `kPlayerInfoBarHeight - 8` high, so this leaves a small margin.
const double _kPieceSize = 22.0;

/// Compact strip showing one player's clock, material, balance and eval.
///
/// Purely presentational: [timeLeft] and [eval] are already resolved by
/// the caller, while material is derived
/// here from [fen] since it's cheap and keeps the call site simple — no
/// history or move list needed, just the current position.
class PlayerInfoBar extends StatelessWidget {
  /// Which side (color) this bar represents.
  final Side side;

  /// Current position, used for material balance and whose turn it is.
  final String fen;

  /// Remaining time for [side], or null to hide the clock (e.g. positions
  /// with no clock data, such as one entered from an arbitrary FEN).
  final Duration? timeLeft;

  final String? eval;

  /// Piece images used for the material label. Defaults to merida; pass
  /// the same assets the board uses so both look alike.
  final PieceAssets? pieceAssets;

  const PlayerInfoBar({
    super.key,
    required this.side,
    required this.fen,
    this.timeLeft,
    this.eval,
    this.pieceAssets,
  });

  @override
  Widget build(BuildContext context) {
    Position? pos;
    try {
      pos = Chess.fromSetup(Setup.parseFen(fen));
    } catch (_) {
      // Malformed FEN: render without material/turn highlight rather than crash.
    }

    final isToMove = pos?.turn == side;
    final diff = pos == null ? null : materialDiffOf(pos);
    final textStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: isToMove ? FontWeight.bold : FontWeight.normal,
      height: _kLineHeight,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );

    // `SizedBox` here (rather than on the `Container` directly) turns
    // `kPlayerInfoBarHeight` into an enforced invariant, not a hope: the bar
    // physically cannot grow beyond it, so callers computing board side as
    // `maxHeight - kPlayerInfoBarHeight * 2` stay correct by construction.
    return SizedBox(
      height: kPlayerInfoBarHeight,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isToMove
              ? Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: 0.3)
              : null,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: diff == null
                    ? null
                    : _MaterialLabel(
                        side: side,
                        diff: diff,
                        assets: pieceAssets ?? PieceSet.merida.assets,
                        textStyle: textStyle,
                      ),
              ),
            ),
            if (timeLeft != null)
              Text(
                _formatClock(timeLeft!),
                style: textStyle,
                strutStyle: _kFixedStrut,
              ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: eval == null
                    ? null
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _formatEval(eval!),
                          style: textStyle,
                          strutStyle: _kFixedStrut,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatClock(Duration d) {
  final minutes = d.inMinutes;
  final seconds = d.inSeconds % 60;
  return '${DisplayStrings.clock} $minutes:${seconds.toString().padLeft(2, '0')}';
}

String _formatEval(String eval) {
  return '${DisplayStrings.evalBalance} $eval';
}

/// Renders the point total ("+4") followed by the roles that make it up,
/// most valuable first, omitting any role tied between the two sides.
/// Hidden entirely when material is identical.
class _MaterialLabel extends StatelessWidget {
  final Side side;
  final MaterialDiff diff;
  final PieceAssets assets;

  /// Style shared with the clock and eval texts so all three render alike.
  final TextStyle? textStyle;
  const _MaterialLabel({
    required this.side,
    required this.diff,
    required this.assets,
    required this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    final perRole = diff.perRoleFor(side);
    if (perRole.isEmpty) return const SizedBox.shrink();

    final total = (diff.totalFor(side) / 100).round();
    final roles = perRole.keys.toList()
      ..sort((a, b) => pieceValues[b]!.compareTo(pieceValues[a]!));
    final scheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${total >= 0 ? '+' : ''}$total',
          style: total >= 0
              ? textStyle
              : textStyle?.merge(TextStyle(color: scheme.error)),
          strutStyle: _kFixedStrut,
        ),
        const SizedBox(width: 4),

        // Only the pieces shrink when space is tight; the total keeps its size.
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final role in roles)
                  Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: _RolePiece(
                      image: assets[_kindOf(role)]!,
                      negative: perRole[role]! < 0,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A piece image preceded by a "+" or "-" sign.
///
/// The piece is drawn as a flat silhouette in a theme color, so it stays
/// legible on light and dark bars whatever its original colors.
class _RolePiece extends StatelessWidget {
  final ImageProvider image;
  final bool negative;

  const _RolePiece({required this.image, required this.negative});

  @override
  Widget build(BuildContext context) {
    final signColor = negative
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          negative ? '-' : '+',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: signColor,
            height: 1.0,
          ),
        ),
        ColorFiltered(
          colorFilter: ColorFilter.mode(signColor, BlendMode.srcIn),
          child: Image(image: image, width: _kPieceSize, height: _kPieceSize),
        ),
      ],
    );
  }
}

/// Chessground piece kind used to draw each role. Only the white variants
/// are needed: the image is tinted to a single color before display.
const _kinds = {
  Role.pawn: PieceKind.whitePawn,
  Role.knight: PieceKind.whiteKnight,
  Role.bishop: PieceKind.whiteBishop,
  Role.rook: PieceKind.whiteRook,
  Role.queen: PieceKind.whiteQueen,
};

PieceKind _kindOf(Role role) => _kinds[role]!;
