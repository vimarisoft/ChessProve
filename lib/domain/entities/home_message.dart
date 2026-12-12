// domain/entities/home_message.dart

import 'error_scope.dart';
import 'tag_trend.dart';

/// What the home screen tells the user. It carries only the facts the text
/// needs; the presentation layer turns it into a localized string.
sealed class HomeMessage {
  const HomeMessage();
}

/// Plain greeting, shown when there is nothing more specific to say.
class WelcomeMessage extends HomeMessage {
  const WelcomeMessage();
}

/// The local database has no games yet.
class NoGamesMessage extends HomeMessage {
  const NoGamesMessage();
}

/// Why a tag is worth training.
enum SuggestionReason { frequent, worsening }

/// A tag of the recent errors worth training, for the given [reasons].
/// [trend] holds the tag and its shares in the current and previous windows.
class TagSuggestionMessage extends HomeMessage {
  final ErrorScope scope;
  final Set<SuggestionReason> reasons;
  final TagTrend trend;

  const TagSuggestionMessage({
    required this.scope,
    required this.reasons,
    required this.trend,
  });
}

/// The tag whose share of errors dropped the most. Informational.
class ImprovementMessage extends HomeMessage {
  final ErrorScope scope;
  final TagTrend trend;

  const ImprovementMessage({required this.scope, required this.trend});
}

/// A habit (time, clock, quick material loss) that got worse. Informational.
class HabitMessage extends HomeMessage {
  final TagTrend trend;

  const HabitMessage(this.trend);
}
