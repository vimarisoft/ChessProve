// lib/presentation/theme/app_colors.dart

import 'package:material_ui/material_ui.dart';

/// Semantic colors for move quality and UI status roles, resolved per theme
/// brightness.
///
/// Built from the active [ColorScheme] with [AppColors.fromScheme] so that
/// [blunder] always follows the theme's error color.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color excellent;
  final Color good;
  final Color inaccuracy;
  final Color mistake;
  final Color blunder;
  final Color success;
  final Color warning;
  final Color lostOpportunity;
  final Color openingImprovement;

  const AppColors({
    required this.excellent,
    required this.good,
    required this.inaccuracy,
    required this.mistake,
    required this.blunder,
    required this.success,
    required this.warning,
    required this.lostOpportunity,
    required this.openingImprovement,
  });

  /// Darker tones on light themes and lighter tones on dark themes keep
  /// enough contrast against the surface.
  factory AppColors.fromScheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return AppColors(
      excellent: isDark ? Colors.green.shade300 : Colors.green.shade700,
      good: isDark ? Colors.teal.shade200 : Colors.teal.shade700,
      inaccuracy: isDark ? Colors.amber.shade300 : Colors.amber.shade800,
      mistake: isDark ? Colors.deepOrange.shade300 : Colors.deepOrange.shade700,
      blunder: scheme.error,
      success: isDark ? Colors.green.shade300 : Colors.green.shade700,
      warning: isDark ? Colors.orange.shade300 : Colors.orange.shade700,
      lostOpportunity: isDark ? Colors.cyan.shade200 : Colors.cyan.shade700,
      openingImprovement: isDark ? Colors.teal.shade200 : Colors.teal.shade700,
    );
  }

  @override
  AppColors copyWith({
    Color? excellent,
    Color? good,
    Color? inaccuracy,
    Color? mistake,
    Color? blunder,
    Color? success,
    Color? warning,
    Color? lostOpportunity,
    Color? openingImprovement,
  }) => AppColors(
    excellent: excellent ?? this.excellent,
    good: good ?? this.good,
    inaccuracy: inaccuracy ?? this.inaccuracy,
    mistake: mistake ?? this.mistake,
    blunder: blunder ?? this.blunder,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    lostOpportunity: lostOpportunity ?? this.lostOpportunity,
    openingImprovement: openingImprovement ?? this.openingImprovement,
  );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      excellent: Color.lerp(excellent, other.excellent, t)!,
      good: Color.lerp(good, other.good, t)!,
      inaccuracy: Color.lerp(inaccuracy, other.inaccuracy, t)!,
      mistake: Color.lerp(mistake, other.mistake, t)!,
      blunder: Color.lerp(blunder, other.blunder, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      lostOpportunity: Color.lerp(lostOpportunity, other.lostOpportunity, t)!,
      openingImprovement: Color.lerp(
        openingImprovement,
        other.openingImprovement,
        t,
      )!,
    );
  }
}

/// Shortcut to the [AppColors] registered in the current theme.
extension AppColorsContext on BuildContext {
  /// Falls back to colors derived from the scheme when the extension is not
  /// registered (e.g. in tests or previews).
  AppColors get appColors =>
      Theme.of(this).extension<AppColors>() ??
      AppColors.fromScheme(Theme.of(this).colorScheme);
}

/// Contrast helpers for text and icons drawn over a solid color.
extension ColorContrast on Color {
  /// White or black, whichever reads better over this color.
  Color get onColor =>
      ThemeData.estimateBrightnessForColor(this) == Brightness.dark
      ? Colors.white
      : Colors.black;
}
