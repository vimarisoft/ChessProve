import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

/// An option of the sheet: label, icon, the route to open and the screen
/// configuration (`extra`) the destination expects.
class SheetAction {
  final String label;
  final IconData icon;
  final String route;
  final Object? extra;

  const SheetAction({
    required this.label,
    required this.icon,
    required this.route,
    this.extra,
  });
}

/// Opens the sheet and returns the option the user picked, or `null` if it
/// was dismissed. The caller performs the navigation.
Future<SheetAction?> showErrorActionSheet(
  BuildContext context, {
  required List<String> filterLabels,
  required List<SheetAction> actions,
}) {
  return showModalBottomSheet<SheetAction>(
    context: context,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) =>
        ErrorActionSheet(filterLabels: filterLabels, actions: actions),
  );
}

/// Fixed title, chips with the filters that select the errors and one button
/// per action. The first action is the primary one.
class ErrorActionSheet extends StatelessWidget {
  final List<String> filterLabels;
  final List<SheetAction> actions;

  const ErrorActionSheet({
    super.key,
    required this.filterLabels,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.errorActionsTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (filterLabels.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final label in filterLabels) Chip(label: Text(label)),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              spacing: 8,
              children: [
                for (final (index, action) in actions.indexed)
                  Expanded(
                    child: _ActionButton(action: action, primary: index == 0),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final SheetAction action;
  final bool primary;

  const _ActionButton({required this.action, required this.primary});

  @override
  Widget build(BuildContext context) {
    void pop() => Navigator.of(context).pop(action);
    final icon = Icon(action.icon);
    final label = Text(action.label);
    return primary
        ? FilledButton.icon(onPressed: pop, icon: icon, label: label)
        : OutlinedButton.icon(onPressed: pop, icon: icon, label: label);
  }
}
