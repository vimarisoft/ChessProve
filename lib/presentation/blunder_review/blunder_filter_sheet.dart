// presentation/blunder_review/blunder_filter_sheet.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chess_prove/l10n/app_localizations.dart';

import 'package:chess_prove/presentation/shared/widgets/filters/blunder_common_sections.dart';
import 'package:chess_prove/presentation/shared/widgets/filters/generic_filter_sheet.dart';

import '../../../domain/entities/blunder_common_criteria.dart';
import '../../../domain/entities/blunder_review_filter.dart';
import '../shared/widgets/filters/filter_sheet_section.dart';
import 'blunder_review_notifier.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderFilterSheet
// ─────────────────────────────────────────────────────────────────────────────

/// Modal bottom sheet that exposes the full set of filter and sort controls
/// for the blunder review master list.
///
/// ## Draft pattern
///
/// Changes made inside the sheet do **not** affect the live list until the
/// user taps "Apply". The sheet initializes a [BlunderReviewFilter] draft
/// from the notifier's current state on open, and all widget interactions
/// update only the local draft. "Apply" calls
/// [BlunderReviewNotifier.applyFilter] with the final draft and closes the
/// sheet. Dismissing the sheet discards the draft.
///
/// ## Sections
///
/// "Sort" is local: it orders an already-loaded list and has no equivalent
/// in the trainer. Everything else (tags, phase, review status, dates,
/// opening) comes from [BlunderCommonSections], shared with
/// [BlunderTrainerCriteriaSheet].
///
/// The sheet is laid out by [GenericFilterSheet]: the "Apply" button stays
/// visible below the scrollable sections.
/// The type/hanging-piece/phase/reviewed sections come from
/// `blunder_common_criteria_sections.dart`, shared with
/// [BlunderTrainerCriteriaSheet] so both screens gain new common filters
/// automatically. "Sort" stays local — it orders an already-loaded list
/// and has no equivalent in the trainer.
///
/// The "Material loss"" section is hidden when
/// [BlunderTypeFilter.opportunitiesOnly] is selected, since hanging-piece
/// subtypes only apply to blunders.
///
/// ## Why ConsumerStatefulWidget
///
/// - Gives access to [WidgetRef] without passing `ref` as a constructor
///   parameter.
/// - Stateful lifecycle holds the [BlunderReviewFilter] draft locally
///   without putting transient UI state into the notifier.
class BlunderFilterSheet extends ConsumerStatefulWidget {
  const BlunderFilterSheet({super.key});

  @override
  ConsumerState<BlunderFilterSheet> createState() => _BlunderFilterSheetState();
}

class _BlunderFilterSheetState extends ConsumerState<BlunderFilterSheet> {
  /// Local draft of the filter settings, mutated by each section's
  /// callbacks. The notifier is only updated when the user taps "Apply".
  late BlunderReviewFilter _draft;

  @override
  void initState() {
    super.initState();
    // Capture the current filter as the initial draft so the user sees
    // their previously applied settings when reopening the sheet.
    _draft = ref.read(blunderReviewProvider).filter;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return GenericFilterSheet(
      title: l10n.filters,
      onApply: _apply,
      onClear: _clearFilters,
      canClear: !_draft.common.isDefault,
      sections: [
        _buildSortSection(context),
        const SizedBox(height: 20),
        BlunderCommonSections(value: _draft.common, onChanged: _setCommon),
      ],
    );
  }

  /// Replaces the common criteria of the draft.
  void _setCommon(BlunderCommonCriteria common) {
    setState(() => _draft = _draft.copyWith(common: common));
  }

  /// Builds the "Sort" section. Stays local to review — it orders an
  /// already-loaded list and has no equivalent in the trainer.
  Widget _buildSortSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FilterSheetSection(
      label: l10n.sortBy,
      icon: Icons.sort_by_alpha,
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          _sortChip(BlunderReviewSortOrder.byLossDesc, l10n.sortByLoss),
          _sortChip(BlunderReviewSortOrder.byDateDesc, l10n.sortNewest),
          _sortChip(BlunderReviewSortOrder.byDateAsc, l10n.sortOldest),
        ],
      ),
    );
  }

  // ── Chip helper ────────────────────────────────────────────────────────────

  Widget _sortChip(BlunderReviewSortOrder value, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _draft.sort == value,
      onSelected: (_) => setState(() => _draft = _draft.copyWith(sort: value)),
      visualDensity: VisualDensity.compact,
    );
  }

  /// Applies the draft to the review list and closes the sheet.
  void _apply() {
    ref.read(blunderReviewProvider.notifier).applyFilter(_draft);
    Navigator.of(context).pop();
  }

  /// Removes every filter of the draft; the sort order is kept.
  void _clearFilters() => _setCommon(const BlunderCommonCriteria());
}
