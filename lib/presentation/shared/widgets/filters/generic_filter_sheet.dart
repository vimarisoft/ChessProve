/// A reusable bottom sheet for filter/sort dialogs with a consistent layout.
///
/// Takes a list of [sections] (widgets that represent each filter group) and
/// an [onApply] callback. The sheet provides a draggable handle, a title,
/// a scrollable area for the sections, and an "Apply" button.
///
/// Use this to avoid duplicating layout code across different filter screens.
///
/// Example:
/// ```dart
/// GenericFilterSheet(
///   sections: [
///     _buildSortSection(),
///     _buildSpeedSection(),
///   ],
///   onApply: () => Navigator.pop(context),
///   title: 'Custom title',
/// )
library;

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

class GenericFilterSheet extends StatelessWidget {
  final List<Widget> sections; // List of widgets, each one is a section
  final VoidCallback onApply; // Callback when pressing "Apply"
  final String? title; // Optional title, defaults to "Filters and order"

  /// Label of the primary button; defaults to "Apply".
  final String? applyLabel;

  /// Optional icon shown before the primary button label.
  final IconData? applyIcon;

  /// Clears every filter of the draft. When null no clear button is shown.
  final VoidCallback? onClear;

  /// Whether there is anything to clear; disables the clear button when false.
  final bool canClear;
  const GenericFilterSheet({
    super.key,
    required this.sections,
    required this.onApply,
    this.title,
    this.applyLabel,
    this.applyIcon,
    this.onClear,
    this.canClear = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final maxH = MediaQuery.of(context).size.height * 0.80;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle (upper bar)
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.onSurfaceVariant.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Title, with the optional clear button on the right
            Row(
              children: [
                Expanded(
                  child: Text(
                    title ?? l10n.filtersAndSort,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (onClear != null)
                  TextButton(
                    onPressed: canClear ? onClear : null,
                    child: Text(l10n.clearFilters),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Scrollable area with sections
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...sections, // <-- sections are inserted here
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // Primary action, always visible below the scrollable sections
            SizedBox(
              width: double.infinity,
              child: applyIcon == null
                  ? FilledButton(
                      onPressed: onApply,
                      child: Text(applyLabel ?? l10n.actionApply),
                    )
                  : FilledButton.icon(
                      onPressed: onApply,
                      icon: Icon(applyIcon),
                      label: Text(applyLabel ?? l10n.actionApply),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
