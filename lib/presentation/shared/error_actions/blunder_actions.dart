import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/blunder_common_criteria.dart';
import 'package:chess_prove/domain/entities/blunder_entities.dart';
import 'package:chess_prove/domain/entities/error_scope.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/error_actions/error_action_sheet.dart';
import 'package:chess_prove/presentation/shared/move_tags_labels.dart';

/// Icons of the blunder screens, the same wherever they are offered.
const IconData kBlunderTrainerIcon = Icons.fitness_center;
const IconData kBlundersViewerIcon = Icons.error_outline;

/// Names of the filters that select [tag] under [scope]: the tag, plus the
/// scope when it only covers missed opportunities.
List<String> tagFilterLabels(
  AppLocalizations l10n,
  MoveTag tag,
  ErrorScope scope,
) => [tag.chipLabel(l10n), if (scope != ErrorScope.all) l10n.missedOpportunity];

/// Options for the errors selected by [criteria]: train on them or view them.
List<SheetAction> blunderActions(
  AppLocalizations l10n,
  BlunderTrainerCriteria criteria,
) => [
  SheetAction(
    label: l10n.homeActionTrain,
    icon: kBlunderTrainerIcon,
    route: '/blunder-trainer',
    extra: criteria,
  ),
  viewErrorsAction(l10n, criteria.common),
];

/// Opens the blunder review filtered by [criteria]. Unlike the trainer, the
/// review also shows reviewed errors and ignores the error window.
SheetAction viewErrorsAction(
  AppLocalizations l10n,
  BlunderCommonCriteria criteria,
) => SheetAction(
  label: l10n.homeActionViewErrors,
  icon: kBlundersViewerIcon,
  route: '/blunders',
  extra: criteria.copyWith(
    reviewedFilter: ReviewedFilter.all,
    clearWindow: true,
  ),
);
