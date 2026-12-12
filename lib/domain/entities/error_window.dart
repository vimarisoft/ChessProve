// domain/entities/error_window.dart

/// Slice of the user's errors, most recent first: skips the newest [skip]
/// errors and keeps the next [limit].
///
/// `(limit: 100, skip: 0)` is the latest 100 errors and
/// `(limit: 100, skip: 100)` the 100 before them.
typedef ErrorWindow = ({int limit, int skip});
