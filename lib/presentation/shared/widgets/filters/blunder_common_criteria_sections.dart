// presentation/shared/widgets/blunder_common_criteria_sections.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/move_tags_labels.dart';

import '../../../../domain/entities/division.dart' show GamePhase;

import '../../../../domain/entities/blunder_entities.dart' show ReviewedFilter;

/// Multi-select row of chips for the tags of one [MoveTagCategory].
///
/// It reads and writes the whole shared `Set<MoveTag>` but only touches the
/// tags of its own category.
class MoveTagChips extends StatelessWidget {
  final MoveTagCategory category;
  final Set<MoveTag> value;
  final ValueChanged<Set<MoveTag>> onChanged;

  /// Tags to render. Defaults to all tags of [category] when null.
  final List<MoveTag>? availableTags;
  const MoveTagChips({
    super.key,
    required this.category,
    required this.value,
    required this.onChanged,
    this.availableTags,
  });

  @override
  Widget build(BuildContext context) {
    final options = availableTags ?? MoveTag.of(category);
    final selected = value.where((t) => t.category == category).toSet();
    final l10n = AppLocalizations.of(context);

    void update(Set<MoveTag> categorySelection) {
      onChanged({
        ...value.where((t) => t.category != category),
        ...categorySelection,
      });
    }

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final tag in options)
          FilterChip(
            label: Text(tag.chipLabel(l10n)),
            selected: selected.contains(tag),
            onSelected: (checked) => update(
              checked ? {...selected, tag} : selected.difference({tag}),
            ),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}
// ─────────────────────────────────────────────────────────────────────────────
// ReviewedFilterChips
// ─────────────────────────────────────────────────────────────────────────────

/// Single-select row of chips for [ReviewedFilter].
class ReviewedFilterChips extends StatelessWidget {
  final ReviewedFilter value;
  final ValueChanged<ReviewedFilter> onChanged;

  const ReviewedFilterChips({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _chip(ReviewedFilter.all, l10n.reviewedFilterAll),
        _chip(ReviewedFilter.unreviewedOnly, l10n.unreviewed),
        _chip(ReviewedFilter.reviewedOnly, l10n.reviewed),
        _chip(ReviewedFilter.newOnly, l10n.reviewedFilterNew),
      ],
    );
  }

  Widget _chip(ReviewedFilter filter, String label) => ChoiceChip(
    label: Text(label),
    selected: value == filter,
    onSelected: (_) => onChanged(filter),
    visualDensity: VisualDensity.compact,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// GamePhaseChips
// ─────────────────────────────────────────────────────────────────────────────

/// Multi-select row of chips for `Set<GamePhase>`.
///
/// Follows the same "Todos" meta-chip convention as [HangingPieceChips]: an
/// empty set (or all three phases selected) means no restriction.
class GamePhaseChips extends StatelessWidget {
  final Set<GamePhase> value;
  final ValueChanged<Set<GamePhase>> onChanged;

  const GamePhaseChips({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static const _allValues = [
    GamePhase.opening,
    GamePhase.middle,
    GamePhase.end,
  ];

  static String _label(GamePhase phase, AppLocalizations l10n) =>
      switch (phase) {
        GamePhase.opening => l10n.opening,
        GamePhase.middle => l10n.phaseMiddlegame,
        GamePhase.end => l10n.phaseEndgame,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final allSelected = value.isEmpty;

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        FilterChip(
          label: Text(l10n.filterAll),
          selected: allSelected,
          onSelected: (_) {
            if (!allSelected) onChanged(const {});
          },
          visualDensity: VisualDensity.compact,
        ),
        for (final phase in _allValues)
          FilterChip(
            label: Text(_label(phase, l10n)),
            selected: value.contains(phase),
            onSelected: (checked) {
              final updated = Set<GamePhase>.from(value);
              checked ? updated.add(phase) : updated.remove(phase);
              onChanged(
                updated.length == _allValues.length ? const {} : updated,
              );
            },
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

/// Replacement for `MoveTagChips(category: MoveTagCategory.tacticalTheme)`
/// that groups the ~49 tactical tags into collapsible [TacticalGroup]s so the
/// sheet stays usable. Other categories keep using `MoveTagChips` directly.
class TacticalThemeChips extends StatelessWidget {
  final Set<MoveTag> value;
  final ValueChanged<Set<MoveTag>> onChanged;

  const TacticalThemeChips({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tags = MoveTag.of(MoveTagCategory.tacticalTheme);
    // `notEmitted` holds the values the classifier never produces; hide it.
    final groups = TacticalGroup.values.where(
      (g) => g != TacticalGroup.notEmitted,
    );

    return Column(
      children: [
        for (final group in groups)
          _groupTile(
            group,
            tags.where((t) => t.tacticalGroup == group).toList(),
            l10n,
          ),
      ],
    );
  }

  /// One collapsible group. Its header checkbox is checked when every tag of
  /// the group is selected, empty when none is, and indeterminate otherwise.
  Widget _groupTile(
    TacticalGroup group,
    List<MoveTag> groupTags,
    AppLocalizations l10n,
  ) {
    final selectedCount = groupTags.where(value.contains).length;
    final allSelected = selectedCount == groupTags.length;

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      leading: Checkbox(
        tristate: true,
        value: allSelected ? true : (selectedCount == 0 ? false : null),
        onChanged: (_) => onChanged(
          allSelected
              ? value.difference(groupTags.toSet())
              : {...value, ...groupTags},
        ),
      ),
      title: Text(group.label(l10n)),
      children: [
        MoveTagChips(
          category: MoveTagCategory.tacticalTheme,
          availableTags: groupTags,
          value: value,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
