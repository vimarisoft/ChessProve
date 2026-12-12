// presentation/shared/widgets/filter_sheet_section.dart

import 'package:material_ui/material_ui.dart';

// ─────────────────────────────────────────────────────────────────────────────
// FilterSheetSection
// ─────────────────────────────────────────────────────────────────────────────

/// Labelled section wrapper for use inside filter bottom sheets.
///
/// Renders an all-caps overline label above [child] so each filter group is
/// visually distinct. Used by all filter sheets in the app
/// ([BlunderFilterSheet], [OpeningFilterSheet], etc.) and by [EcoFilterSection]
/// to render consistent section headers without duplicating the style
/// definition.
///
/// ## Usage
///
/// ```dart
/// FilterSheetSection(
///   label: 'Sort',
///   child: Wrap(
///     spacing: 8,
///     children: [
///       ChoiceChip(label: Text('By date'), selected: true, onSelected: (_) {}),
///     ],
///   ),
/// )
/// ```
///
/// This widget is intentionally stateless and layout-only. Filter state is
/// always the responsibility of the enclosing stateful widget.
class FilterSheetSection extends StatelessWidget {
  /// Section label displayed in all-caps above [child], e.g. `'Sort'`.
  final String label;

  /// The filter controls for this section (chips, tiles, toggles, etc.).
  final Widget child;

  /// Optional icon shown before [label].
  final IconData? icon;

  const FilterSheetSection({
    super.key,
    required this.label,
    required this.child,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
