import 'package:material_ui/material_ui.dart';

/// A filter button that displays a badge with the number of active filters.
///
/// Used in app bars to indicate that filters are applied and to open a filter
/// bottom sheet. The badge shows [activeFilterCount] when >0.
///
/// Example:
/// ```dart
/// FilterButtonWithBadge(
///   activeFilterCount: state.activeFilterCount,
///   onPressed: () => _openFilters(),
/// )
class FilterButtonWithBadge extends StatelessWidget {
  final int activeFilterCount;
  final VoidCallback onPressed;
  const FilterButtonWithBadge({
    super.key,
    required this.activeFilterCount,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(icon: const Icon(Icons.tune), onPressed: onPressed),
        if (activeFilterCount > 0)
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '$activeFilterCount',
                  style: TextStyle(fontSize: 10),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
