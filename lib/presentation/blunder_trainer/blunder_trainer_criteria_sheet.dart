// presentation/blunder_trainer/blunder_trainer_criteria_sheet.dart

import 'package:material_ui/material_ui.dart';

import 'package:chess_prove/l10n/app_localizations.dart';

import 'package:chess_prove/presentation/shared/widgets/filters/blunder_common_sections.dart';
import 'package:chess_prove/presentation/shared/widgets/filters/filter_sheet_section.dart';
import 'package:chess_prove/presentation/shared/widgets/filters/generic_filter_sheet.dart';

import '../../../domain/entities/blunder_common_criteria.dart';
import '../../../domain/entities/blunder_entities.dart';

import 'blunder_trainer_state.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BlunderTrainerCriteriaSheet
// ─────────────────────────────────────────────────────────────────────────────

/// Bottom sheet that lets the user configure the criteria for a new training
/// session before it starts.
///
/// ## Controls
///
/// "Order" and "Number of errors" are trainer-only. The filters (tags, phase,
/// review status, dates, opening) come from [BlunderCommonSections], shared
/// with [BlunderFilterSheet]. The sheet is laid out by [GenericFilterSheet].
///
/// The type/hanging-piece/reviewed/phase sections are shared with
/// [BlunderFilterSheet] via `blunder_common_criteria_sections.dart`, so both
/// screens stay in sync automatically when a new shared filter is added.
///
/// "Number of errors" sets [BlunderTrainerCriteria.errorCount]. Since the
/// trainer always mixes errors 1:1 with correct moves, the resulting session
/// shows twice this value in total.
///
/// ## Usage
///
/// ```dart
/// showBlunderTrainerCriteriaSheet(
///   context: context,
///   onConfirm: (criteria) => notifier.startSession(criteria),
/// );
/// ```
///
/// ## State management
///
/// All state is local to this widget. No Riverpod providers are read here —
/// the sheet is a pure form that emits a value object on confirmation.
class BlunderTrainerCriteriaSheet extends StatefulWidget {
  final ValueChanged<BlunderTrainerCriteria> onConfirm;
  final BlunderTrainerCriteria? initialCriteria;

  const BlunderTrainerCriteriaSheet({
    super.key,
    required this.onConfirm,
    this.initialCriteria,
  });

  @override
  State<BlunderTrainerCriteriaSheet> createState() =>
      _BlunderTrainerCriteriaSheetState();
}

class _BlunderTrainerCriteriaSheetState
    extends State<BlunderTrainerCriteriaSheet> {
  // Draft of the sheet: the shared filters live in one criteria object,
  // the trainer-only settings stay as plain fields.
  late BlunderCommonCriteria _common;
  late BlunderTrainerSortOrder _sortOrder;
  late int _errorCount;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCriteria ?? const BlunderTrainerCriteria();
    _common = initial.common;
    _sortOrder = initial.sortOrder;
    _errorCount = initial.errorCount;
  }

  /// Removes every filter, including the reviewed status. Sort order and
  /// session size are not filters and stay as they are.
  void _clearFilters() =>
      setState(() => _common = const BlunderCommonCriteria());

  void _confirm() {
    widget.onConfirm(
      BlunderTrainerCriteria(
        common: _common,
        sortOrder: _sortOrder,
        errorCount: _errorCount,
      ),
    );
    Navigator.of(context).pop();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return GenericFilterSheet(
      title: l10n.trainerSetupTitle,
      applyLabel: l10n.startTraining,
      applyIcon: Icons.play_arrow_rounded,
      onApply: _confirm,
      onClear: _clearFilters,
      canClear: !_common.isDefault,
      sections: [
        FilterSheetSection(
          label: l10n.order,
          icon: Icons.sort_by_alpha,
          child: SegmentedButton<BlunderTrainerSortOrder>(
            segments: [
              ButtonSegment(
                value: BlunderTrainerSortOrder.random,
                label: Text(l10n.orderRandom),
                icon: const Icon(Icons.shuffle),
              ),
              ButtonSegment(
                value: BlunderTrainerSortOrder.byDifficulty,
                label: Text(l10n.orderMostFailed),
                icon: const Icon(Icons.warning),
              ),
            ],
            selected: {_sortOrder},
            onSelectionChanged: (s) => setState(() => _sortOrder = s.first),
          ),
        ),
        const SizedBox(height: 20),
        FilterSheetSection(
          label: l10n.blunderCountLabel,
          icon: Icons.format_list_numbered,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Slider(
                value: _errorCount.toDouble(),
                min: 1,
                max: kTrainerMaxBatchSize.toDouble(),
                divisions: kTrainerMaxBatchSize - 1,
                label:
                    '${l10n.blundersCount(_errorCount)} · ${l10n.positionsCount(_errorCount * 2)}',
                onChanged: (v) => setState(() => _errorCount = v.round()),
              ),
              Text(
                '${l10n.blundersCount(_errorCount)} · ${l10n.positionsCountInTotal(_errorCount * 2)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        BlunderCommonSections(
          value: _common,
          onChanged: (c) => setState(() => _common = c),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// showBlunderTrainerCriteriaSheet
// ─────────────────────────────────────────────────────────────────────────────

void showBlunderTrainerCriteriaSheet({
  required BuildContext context,
  BlunderTrainerCriteria? initialCriteria,
  required ValueChanged<BlunderTrainerCriteria> onConfirm,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => BlunderTrainerCriteriaSheet(
      onConfirm: onConfirm,
      initialCriteria: initialCriteria,
    ),
  );
}
