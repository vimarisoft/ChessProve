import 'dart:io';

import 'package:intl/intl.dart';

extension DateFormatExtension on DateTime {
  String toLocalDate() {
    final locale = Platform.localeName; // e.g. "es_ES", "en_US"
    return DateFormat.yMd(locale).format(this);
  }
}

extension NullableChessEvalExtension on int? {
  /// Returns formatted centipawns or '—' if null.
  String toCentipawnDisplay() =>
      this == null ? '—' : (this! / 100).toStringAsFixed(2);
}

extension NullableChessMateExtension on int? {
  /// Returns formatted centipawns or '—' if null.
  String toMateDisplay() => this == null ? '—' : '#${this!}';
}
