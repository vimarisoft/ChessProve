// lib/presentation/shared/widgets/game_info/game_players_row.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/game.dart';

/// Single-line summary of both players, e.g. `Alice (1850)  vs  Bob (1790)`.
///
/// The user's side (from [Game.annotation]) is rendered in bold when known.
/// When [showWinnerStar] is true, a small star marks the winning side.
/// Both names are wrapped in [Flexible] with ellipsis so long names or
/// narrow screens degrade gracefully instead of overflowing.
class GamePlayersRow extends StatelessWidget {
  final Game game;
  final bool showWinnerStar;

  const GamePlayersRow({
    super.key,
    required this.game,
    this.showWinnerStar = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mutedStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final userIsWhite = game.annotation?.userIsWhite;

    return Row(
      children: [
        Flexible(
          child: _PlayerLabel(
            text: '${game.whiteName} (${game.whiteRating})',
            bold: userIsWhite == true,
            isWinner: showWinnerStar && game.winner == 'white',
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text('vs', style: mutedStyle),
        ),
        Flexible(
          child: _PlayerLabel(
            text: '${game.blackName} (${game.blackRating})',
            bold: userIsWhite == false,
            isWinner: showWinnerStar && game.winner == 'black',
            alignRight: true,
          ),
        ),
      ],
    );
  }
}

/// One player's name+rating, with an optional trailing/leading winner star
/// depending on [alignRight] so the star always sits toward the row centre.
class _PlayerLabel extends StatelessWidget {
  final String text;
  final bool bold;
  final bool isWinner;
  final bool alignRight;

  const _PlayerLabel({
    required this.text,
    required this.bold,
    required this.isWinner,
    this.alignRight = false,
  });

  @override
  Widget build(BuildContext context) {
    final nameText = Flexible(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
    final star = isWinner
        ? const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Icon(Icons.star, color: Colors.amber, size: 14),
          )
        : const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: alignRight ? [star, nameText] : [nameText, star],
    );
  }
}
