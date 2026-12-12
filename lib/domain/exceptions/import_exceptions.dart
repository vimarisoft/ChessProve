/// Errors raised while fetching data. Their messages are for
/// logs; the UI builds its own localized text from the type and the data.
library;

/// Lichess is rate-limiting the app.
class RateLimitException implements Exception {
  /// How long to wait before retrying, when known.
  final Duration? retryAfter;

  const RateLimitException({this.retryAfter});

  @override
  String toString() => retryAfter == null
      ? 'Lichess request limit reached. Wait a minute before trying again.'
      : 'Wait ${retryAfter!.inSeconds} more seconds before trying again.';
}

/// The requested user or resource does not exist .
class NotFoundException implements Exception {
  const NotFoundException();

  @override
  String toString() => 'Not found Exception (404)';
}

/// Any other HTTP error or network failure.
class ApiException implements Exception {
  /// HTTP status code, if available. Null for network-level failures.
  final int? statusCode;

  /// Description of what went wrong, for logs.
  final String message;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => 'ApiException(${statusCode ?? "no status"}): $message';
}
