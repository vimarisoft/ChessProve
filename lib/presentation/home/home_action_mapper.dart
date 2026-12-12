import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/error_scope.dart';
import 'package:chess_prove/domain/entities/home_action.dart';
import 'package:chess_prove/domain/entities/home_message.dart';
import 'package:chess_prove/domain/entities/home_target.dart';
import 'package:chess_prove/domain/entities/tag_trend.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/error_actions/blunder_actions.dart';
import 'package:chess_prove/presentation/shared/error_actions/error_action_sheet.dart';

/// What the home screen shows for a [HomeAction]: text, icon, the filters it
/// refers to and the options it offers. Without [actions] it is informative.
class HomeActionView {
  final String message;
  final IconData icon;
  final Color color;
  final List<String> filterLabels;
  final List<SheetAction> actions;

  const HomeActionView({
    required this.message,
    required this.icon,
    required this.color,
    this.filterLabels = const [],
    this.actions = const [],
  });
}

extension HomeActionPresentation on HomeAction {
  /// Combines the message and target presentations into one view.
  HomeActionView view(AppLocalizations l10n, ColorScheme colors) {
    final style = message.styleFor(colors);
    return HomeActionView(
      message: message.text(l10n),
      icon: style.icon,
      color: style.color,
      filterLabels: message.filterLabels(l10n),
      actions: target?.items(l10n) ?? const [],
    );
  }
}

/// Text, filters and icon of each message. [text] and [styleFor] are
/// exhaustive, so a new [HomeMessage] subtype must be handled there; a
/// message without filters needs nothing in [filterLabels].
extension on HomeMessage {
  String text(AppLocalizations l10n) => switch (this) {
    WelcomeMessage() => l10n.homeGreeting,
    NoGamesMessage() => l10n.homeNoGames,
    TagSuggestionMessage(:final scope, :final reasons, :final trend) =>
      _suggestionText(l10n, scope, reasons, trend),
    ImprovementMessage(:final scope, :final trend) =>
      scope == ErrorScope.all
          ? l10n.homeTagImproving(
              _tagName(l10n, scope, trend),
              trend.previousPercent,
              trend.currentPercent,
            )
          : l10n.homeTagImprovingMisses(
              _tagName(l10n, scope, trend),
              trend.previousPercent,
              trend.currentPercent,
            ),
    HabitMessage(:final trend) => l10n.homeTagWorsening(
      _tagName(l10n, ErrorScope.all, trend),
      trend.previousPercent,
      trend.currentPercent,
    ),
  };

  List<String> filterLabels(AppLocalizations l10n) => switch (this) {
    TagSuggestionMessage(:final scope, :final trend) => tagFilterLabels(
      l10n,
      trend.tag,
      scope,
    ),
    _ => const [],
  };

  ({IconData icon, Color color}) styleFor(ColorScheme colors) => switch (this) {
    WelcomeMessage() => (
      icon: Icons.waving_hand_outlined,
      color: colors.primary,
    ),
    NoGamesMessage() => (
      icon: Icons.cloud_download_outlined,
      color: colors.secondary,
    ),
    TagSuggestionMessage() => (
      icon: Icons.tips_and_updates_outlined,
      color: colors.tertiary,
    ),
    ImprovementMessage() => (
      icon: Icons.thumb_up_alt_outlined,
      color: colors.primary,
    ),
    HabitMessage() => (icon: Icons.warning_amber_outlined, color: colors.error),
  };
}

/// Options of each target.
extension on HomeTarget {
  List<SheetAction> items(AppLocalizations l10n) => switch (this) {
    ImportGamesTarget(:final mode) => [
      SheetAction(
        label: l10n.homeActionImport,
        icon: Icons.cloud_download_outlined,
        route: '/games',
        extra: mode,
      ),
    ],
    TrainBlundersTarget(:final criteria) => blunderActions(l10n, criteria),
  };
}

/// Text of a trainer suggestion: depends on whether the tag is among the
/// most frequent, worsening or both.
String _suggestionText(
  AppLocalizations l10n,
  ErrorScope scope,
  Set<SuggestionReason> reasons,
  TagTrend trend,
) {
  final name = _tagName(l10n, scope, trend);
  final frequent = reasons.contains(SuggestionReason.frequent);
  final worsening = reasons.contains(SuggestionReason.worsening);
  return switch ((frequent, worsening)) {
    (true, true) =>
      scope == ErrorScope.all
          ? l10n.homeTagFrequentWorsening(
              name,
              trend.previousPercent,
              trend.currentPercent,
            )
          : l10n.homeTagFrequentWorseningMisses(
              name,
              trend.previousPercent,
              trend.currentPercent,
            ),
    (false, true) =>
      scope == ErrorScope.all
          ? l10n.homeTagWorsening(
              name,
              trend.previousPercent,
              trend.currentPercent,
            )
          : l10n.homeTagWorseningMisses(
              name,
              trend.previousPercent,
              trend.currentPercent,
            ),
    _ =>
      scope == ErrorScope.all
          ? l10n.homeTagFrequent(name, trend.currentPercent)
          : l10n.homeTagFrequentMisses(name, trend.currentPercent),
  };
}

/// Filter names joined for use inside a sentence.
String _tagName(AppLocalizations l10n, ErrorScope scope, TagTrend trend) =>
    tagFilterLabels(l10n, trend.tag, scope).join(' · ');

extension on TagTrend {
  int get currentPercent => (currentShare * 100).round();
  int get previousPercent => (previousShare * 100).round();
}
