// presentation/shared/widgets/eco_filter_section.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/l10n/app_localizations.dart';

import 'filter_sheet_section.dart';

// ─────────────────────────────────────────────────────────────────────────────
// EcoFilterSection
// ─────────────────────────────────────────────────────────────────────────────

/// A two-level ECO opening filter widget shared between the Opening Improvement
/// and Blunder Review filter sheets.
///
/// ## Layout
///
/// Renders a labelled section (using [FilterSheetSection]) containing:
///
/// 1. **Super-group row** — one [ChoiceChip] per ECO letter group (A–E) plus a
///    "All" chip that clears both levels. The chips are sourced from
///    [chess_utils.ecoSuperGroups].
///
/// 2. **Sub-group row** (conditional) — shown only when a super-group is
///    selected and that group contains more than one sub-group (e.g. selecting
///    "B" reveals chips for B0, B1, … B9). Sourced from
///    [chess_utils.ecoGroupsBySuperGroup]. A "All" chip within this row
///    clears the sub-group while keeping the super-group selected.
///
/// ## Usage
///
/// ```dart
/// EcoFilterSection(
///   currentSuperGroup: draft.ecoSuperGroup,
///   currentGroup: draft.ecoGroup,
///   onChanged: (superGroup, group) {
///     setSheetState(
///       () => draft = draft.copyWith(
///         ecoSuperGroup: superGroup,
///         ecoGroup: group,
///       ),
///     );
///   },
/// )
/// ```
///
/// ## Contract
///
/// - [onChanged] is always called with both parameters. When the user selects a
///   super-group chip, [group] is reset to `''`. When the user clears both
///   levels via "All", both [superGroup] and [group] are `''`.
/// - [currentSuperGroup] and [currentGroup] must be kept in sync by the caller
///   (typically via draft state in the parent bottom sheet).
class EcoFilterSection extends StatelessWidget {
  /// Currently selected ECO super-group (first character of the ECO code,
  /// e.g. `'B'`). Empty string means no super-group is selected.
  final String currentSuperGroup;

  /// Currently selected ECO sub-group (first two characters of the ECO code,
  /// e.g. `'B4'`). Empty string means no sub-group is selected within the
  /// current super-group.
  final String currentGroup;

  /// Called whenever the user changes the selection at either level.
  ///
  /// Receives the new [superGroup] and [group] values. Both are always
  /// provided; the caller is responsible for storing them in draft state.
  final void Function(String superGroup, String group) onChanged;

  /// Optional icon shown next to the section label.
  final IconData? icon;

  const EcoFilterSection({
    super.key,
    required this.currentSuperGroup,
    required this.currentGroup,
    required this.onChanged,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final List<(String, String)> superGroups = chess_utils.ecoSuperGroups(l10n);
    const Map<String, List<(String, String)>> groupsBySuperGroup =
        chess_utils.ecoGroupsBySuperGroup;

    return FilterSheetSection(
      label: l10n.opening,
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Super-group chips ─────────────────────────────────────────────
          //
          // "All" clears both levels. Each letter chip sets the super-group
          // and resets the sub-group to '' so stale sub-group selections are
          // never carried over.
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: Text(l10n.filterAll),
                selected: currentSuperGroup.isEmpty,
                onSelected: (_) => onChanged('', ''),
              ),
              ...superGroups.map(
                (sg) => ChoiceChip(
                  label: Text(sg.$2),
                  selected: currentSuperGroup == sg.$1,
                  onSelected: (_) => onChanged(sg.$1, ''),
                ),
              ),
            ],
          ),

          // ── Sub-group chips (conditional) ─────────────────────────────────
          //
          // Only shown when a super-group is selected and that super-group has
          // more than one sub-group. A single-sub-group super-group would show
          // only a redundant "All" chip, which adds no value.
          if (currentSuperGroup.isNotEmpty &&
              (groupsBySuperGroup[currentSuperGroup]?.length ?? 0) > 1) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(l10n.filterAll),
                  selected: currentGroup.isEmpty,
                  onSelected: (_) => onChanged(currentSuperGroup, ''),
                ),
                ...(groupsBySuperGroup[currentSuperGroup] ?? []).map(
                  (g) => ChoiceChip(
                    label: Text(g.$2),
                    selected: currentGroup == g.$1,
                    onSelected: (_) => onChanged(currentSuperGroup, g.$1),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
