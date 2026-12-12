import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:chess_prove/data/datasources/remote/lichess_api_client.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

import 'package:chess_prove/domain/use_cases/games/import_games_params.dart';

/// Localizations for the device locale, for code without a BuildContext.
AppLocalizations currentL10n() {
  final locale = basicLocaleListResolution(
    PlatformDispatcher.instance.locales,
    AppLocalizations.supportedLocales,
  );
  return lookupAppLocalizations(locale);
}

/// Localized, user-facing text for an error raised by the import and
/// Lichess layers.
String errorText(Object error, AppLocalizations l10n) => switch (error) {
  RateLimitException() => l10n.errorLichessRateLimit,
  NotWaitedAFullMinuteBeforeRetry(:final remaining) =>
    l10n.errorLichessWaitSeconds(remaining.inSeconds),
  ImportLimitExceededException() => l10n.errorImportTooMany(kMaxImportGames),
  NotFoundException() => l10n.errorLichessNotFound,
  ApiException() => l10n.errorLichessApi,
  _ => error.toString(),
};
