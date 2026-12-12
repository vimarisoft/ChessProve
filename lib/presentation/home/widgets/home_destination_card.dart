import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/presentation/home/home_destinations.dart';

/// Square-ish card with the icon and title of a [HomeDestination].
class HomeDestinationCard extends StatelessWidget {
  final HomeDestination destination;
  final VoidCallback onTap;

  const HomeDestinationCard({
    super.key,
    required this.destination,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card.filled(
      color: colors.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                destination.icon,
                size: 32,
                color: colors.onPrimaryContainer,
              ),
              const SizedBox(height: 8),
              Text(
                destination.title,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
