// lib/presentation/shared/widgets/game_info/result_badge.dart

import 'package:material_ui/material_ui.dart';

/// Small bordered badge showing a game result string (`1-0`, `0-1`, `Tablas`).
///
/// Promoted from `blunder_detail_body.dart`'s private `_ResultBadge` so it
/// can be reused by [GameInfoHeader].
class ResultBadge extends StatelessWidget {
  final String result;
  const ResultBadge({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        result,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
