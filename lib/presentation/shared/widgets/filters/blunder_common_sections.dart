// presentation/shared/widgets/filters/blunder_common_sections.dart

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/move_tags_labels.dart';

import 'blunder_common_criteria_sections.dart';
import 'eco_filter_section.dart';
import 'filter_sheet_section.dart';

/// Filter sections shared by the blunder review and blunder trainer sheets:
/// classification tags, game phase, review status, date range and opening.
///
/// It edits a [BlunderCommonCriteria] draft held by the enclosing sheet: every
/// change is reported through [onChanged] as a new copy of [value]. Screen
/// specific controls (sort order, session size) stay in each sheet.
class BlunderCommonSections extends StatelessWidget {
  final BlunderCommonCriteria value;
  final ValueChanged<BlunderCommonCriteria> onChanged;

  const BlunderCommonSections({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static const _gap = SizedBox(height: 20);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final category in MoveTagCategory.values) ...[
          FilterSheetSection(
            label: category.label(l10n),
            icon: category.icon,
            child: _tagChips(category),
          ),
          _gap,
        ],
        FilterSheetSection(
          label: l10n.gamePhase,
          icon: Icons.timeline_outlined,
          child: GamePhaseChips(
            value: value.phases,
            onChanged: (v) => onChanged(value.copyWith(phases: v)),
          ),
        ),
        _gap,
        FilterSheetSection(
          label: l10n.reviewStatus,
          icon: Icons.check_circle_outline,
          child: ReviewedFilterChips(
            value: value.reviewedFilter,
            onChanged: (v) => onChanged(value.copyWith(reviewedFilter: v)),
          ),
        ),
        _gap,
        FilterSheetSection(
          label: l10n.dateRange,
          icon: Icons.date_range_outlined,
          child: Column(
            children: [
              _DateLimitTile(
                icon: Icons.calendar_today_outlined,
                title: l10n.dateFrom,
                emptyLabel: l10n.noLowerLimit,
                pickerHelp: l10n.pickStartDate,
                clearTooltip: l10n.clearDateFrom,
                date: value.dateFrom,
                firstDate: DateTime(2010),
                lastDate: value.dateTo ?? DateTime.now(),
                onPicked: (d) => onChanged(value.copyWith(dateFrom: d)),
                onClear: () => onChanged(value.copyWith(clearDateFrom: true)),
              ),
              _DateLimitTile(
                icon: Icons.calendar_month_outlined,
                title: l10n.dateTo,
                emptyLabel: l10n.noUpperLimit,
                pickerHelp: l10n.pickEndDate,
                clearTooltip: l10n.clearDateTo,
                date: value.dateTo,
                firstDate: value.dateFrom ?? DateTime(2010),
                lastDate: DateTime.now(),
                onPicked: (d) => onChanged(value.copyWith(dateTo: d)),
                onClear: () => onChanged(value.copyWith(clearDateTo: true)),
              ),
            ],
          ),
        ),
        _gap,
        EcoFilterSection(
          icon: Icons.menu_book_outlined,
          currentSuperGroup: value.ecoSuperGroup,
          currentGroup: value.ecoGroup,
          onChanged: (superGroup, group) => onChanged(
            value.copyWith(ecoSuperGroup: superGroup, ecoGroup: group),
          ),
        ),
      ],
    );
  }

  /// Chips of [category]. `tacticalTheme` is grouped because it holds ~49
  /// tags; every other category renders flat.
  Widget _tagChips(MoveTagCategory category) {
    void setTags(Set<MoveTag> tags) => onChanged(value.copyWith(tags: tags));

    if (category == MoveTagCategory.tacticalTheme) {
      return TacticalThemeChips(value: value.tags, onChanged: setTags);
    }
    return MoveTagChips(
      category: category,
      value: value.tags,
      onChanged: setTags,
    );
  }
}

/// One optional date limit: shows the chosen day (or [emptyLabel]), opens a
/// date picker on tap and offers a clear button once a date is set.
class _DateLimitTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String emptyLabel;
  final String pickerHelp;
  final String clearTooltip;
  final DateTime? date;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime> onPicked;
  final VoidCallback onClear;

  const _DateLimitTile({
    required this.icon,
    required this.title,
    required this.emptyLabel,
    required this.pickerHelp,
    required this.clearTooltip,
    required this.date,
    required this.firstDate,
    required this.lastDate,
    required this.onPicked,
    required this.onClear,
  });

  static final _format = DateFormat('dd/MM/yyyy');

  @override
  Widget build(BuildContext context) {
    final current = date;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 20),
      title: Text(title),
      subtitle: Text(
        current == null ? emptyLabel : _format.format(current),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      trailing: current == null
          ? null
          : IconButton(
              icon: const Icon(Icons.clear, size: 18),
              tooltip: clearTooltip,
              onPressed: onClear,
            ),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: current ?? lastDate,
          firstDate: firstDate,
          lastDate: lastDate,
          helpText: pickerHelp,
        );
        if (picked != null) onPicked(picked);
      },
    );
  }
}
