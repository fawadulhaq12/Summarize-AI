import 'package:flutter/material.dart';

/// Design tokens for Summarize AI — Sage, Olive & Cream Palette
class AppColors {
  AppColors._();

  static AppPalette of(BuildContext context) =>
      AppPalette(Theme.of(context).brightness);

  // Primary Palette (Olive / Deep Sage)
  static const Color primary = Color(0xFF50732A);
  static const Color primaryDark = Color(0xFF2E4417);
  static const Color studyWizardPrimary = Color(0xFF3C5810);
  static const Color primaryLight = Color(0xFFE2EED2);
  static const Color primaryTint = Color(0xFFEFF5E5);
  static const Color secondary = Color(0xFF2E4417);
  static const Color secondaryLight = Color(0xFFF8FAF3);

  // Background & Surface
  static const Color background = Color(0xFFF3F7EA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF8FAF3);
  static const Color surfaceElevated = Color(0xFFFFFFFF);

  // Dark Mode Tokens (Sage & Charcoal-Olive Palette)
  static const Color darkBackground = Color(0xFF141713);
  static const Color darkSurface = Color(0xFF20251E);
  static const Color darkSurfaceSubtle = Color(0xFF272E24);
  static const Color darkSurfaceElevated = Color(0xFF30382C);
  static const Color darkBorder = Color(0xFF495544);
  static const Color darkBorderFocus = Color(0xFF86B353);
  static const Color darkPrimary = Color(0xFF86B353);
  static const Color darkPrimaryDark = Color(0xFF98C761);
  static const Color darkPrimaryLight = Color(0xFF243314);
  static const Color darkPrimaryContainer = Color(0xFF263615);
  static const Color darkTextPrimary = Color(0xFFF3F7EA);
  static const Color darkTextSecondary = Color(0xFFC1CBB7);
  static const Color darkTextTertiary = Color(0xFF75836B);
  static const Color darkError = Color(0xFFF87171);
  static const Color darkErrorLight = Color(0xFF3B1818);

  // Typography Colors (Enhanced Clarity & Contrast System)
  static const Color textPrimary = Color(0xFF171B13);
  static const Color textSecondary = Color(0xFF303B2B);
  static const Color textTertiary = Color(0xFF485442);
  static const Color textLight = Color(0xFFFFFFFF);

  // Status & Semantic
  static const Color success = Color(0xFF2E4417);
  static const Color successLight = Color(0xFFE2EED2);
  static const Color warning = Color(0xFFB45309);
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF50732A);
  static const Color infoLight = Color(0xFFEFF5E5);

  // Borders & Dividers
  static const Color border = Color(0xFFD4DEC8);
  static const Color borderFocus = Color(0xFF2E4417);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF638737), Color(0xFF456123)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFFE2EED2), Color(0xFFEFF5E5), Color(0xFFFAFDF5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient darkHeroGradient = LinearGradient(
    colors: [darkPrimaryContainer, darkSurface, darkSurfaceElevated],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static Color strongAccent(ColorScheme colors) =>
      colors.brightness == Brightness.dark ? colors.primary : primaryDark;

  static const LinearGradient splashGradient = LinearGradient(
    colors: [Color(0xFF6C8D3F), Color(0xFF4E6B2C), Color(0xFF2B3A19)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient cardGlow = LinearGradient(
    colors: [Color(0xFFE8F1DA), Color(0xFFF8FAF3)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Colors for controls and surfaces that follow the current app theme.
class AppPalette {
  const AppPalette(this.brightness);

  final Brightness brightness;
  bool get isDark => brightness == Brightness.dark;

  Color get background =>
      isDark ? AppColors.darkBackground : AppColors.background;
  Color get surface => isDark ? AppColors.darkSurface : AppColors.surface;
  Color get surfaceSubtle =>
      isDark ? AppColors.darkSurfaceSubtle : AppColors.surfaceSubtle;
  Color get surfaceElevated =>
      isDark ? AppColors.darkSurfaceElevated : AppColors.surfaceElevated;
  Color get border => isDark ? AppColors.darkBorder : AppColors.border;
  Color get borderFocus =>
      isDark ? AppColors.darkBorderFocus : AppColors.borderFocus;
  Color get textPrimary =>
      isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
  Color get textSecondary =>
      isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
  Color get textTertiary =>
      isDark ? AppColors.darkTextSecondary : AppColors.textTertiary;
  Color get primaryLight =>
      isDark ? AppColors.darkPrimaryContainer : AppColors.primaryLight;
  Color get primaryTint =>
      isDark ? AppColors.darkSurfaceSubtle : AppColors.primaryTint;
  Color get secondaryLight =>
      isDark ? AppColors.darkSurfaceSubtle : AppColors.secondaryLight;
  Color get primaryAccent => isDark ? AppColors.darkPrimary : AppColors.primary;
  Color get primaryDarkAccent =>
      isDark ? AppColors.darkPrimaryDark : AppColors.primaryDark;
  Color get secondaryAccent =>
      isDark ? AppColors.darkPrimaryDark : AppColors.secondary;
  Color get success => isDark ? AppColors.darkPrimaryDark : AppColors.success;
  Color get successLight =>
      isDark ? AppColors.darkPrimaryContainer : AppColors.successLight;
  Color get warning => isDark ? const Color(0xFFF2B662) : AppColors.warning;
  Color get warningLight =>
      isDark ? const Color(0xFF3E301A) : AppColors.warningLight;
  Color get error => isDark ? AppColors.darkError : AppColors.error;
  Color get errorLight =>
      isDark ? AppColors.darkErrorLight : AppColors.errorLight;
  Color get info => isDark ? AppColors.darkPrimary : AppColors.info;
  Color get infoLight =>
      isDark ? AppColors.darkSurfaceElevated : AppColors.infoLight;

  Color foreground(Color lightColor) {
    if (!isDark || lightColor.computeLuminance() >= 0.36) return lightColor;
    return Color.lerp(lightColor, AppColors.darkTextPrimary, 0.62)!;
  }

  Color tintedSurface(Color lightColor) {
    if (!isDark) return lightColor;
    return Color.lerp(surface, lightColor, 0.12)!;
  }

  Color outline(Color lightColor) => isDark ? border : lightColor;
}
