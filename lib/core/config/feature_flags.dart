/// Compile-time switches for optional features.
library;

/// Shows the opening screens (improvements and trainer). Off by default;
/// enable it with `--dart-define=OPENINGS=true`.
const bool kOpeningsEnabled = bool.fromEnvironment('OPENINGS');
