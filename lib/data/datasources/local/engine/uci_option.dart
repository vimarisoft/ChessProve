// lib/data/datasources/local/engine/uci_option.dart

/// A UCI option represented by its name and raw string value.
///
/// The value must already be formatted as the engine expects it (`"true"` for
/// a check, `"100"` for a spin, and so on).
///
/// ```dart
/// const UciOption('UCI_Elo', '1600')
/// ```
class UciOption {
  const UciOption(this.name, this.value);

  final String name;
  final String value;
}
