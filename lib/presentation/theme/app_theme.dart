// lib/presentation/theme/app_theme.dart

import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/presentation/theme/app_colors.dart';

/// Light and dark [ThemeData] of the app, both generated from one seed color.
abstract final class AppTheme {
  static const Color _seed = Colors.cyan;

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      extensions: [AppColors.fromScheme(scheme)],
    );
  }
}
