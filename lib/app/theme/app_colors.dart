import 'package:flutter/material.dart';

/// Design tokens for Summarize AI — Sage, Olive & Cream Palette
class AppColors {
  AppColors._();

  // Primary Palette (Olive / Deep Sage)
  static const Color primary = Color(0xFF50732A);
  static const Color primaryDark = Color(0xFF2E4417);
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
  static const Color darkBackground = Color(0xFF131710);
  static const Color darkSurface = Color(0xFF1C2219);
  static const Color darkSurfaceSubtle = Color(0xFF22291F);
  static const Color darkSurfaceElevated = Color(0xFF273024);
  static const Color darkBorder = Color(0xFF2E3829);
  static const Color darkBorderFocus = Color(0xFF86B353);
  static const Color darkPrimary = Color(0xFF86B353);
  static const Color darkPrimaryDark = Color(0xFF98C761);
  static const Color darkPrimaryLight = Color(0xFF243314);
  static const Color darkPrimaryContainer = Color(0xFF263615);
  static const Color darkTextPrimary = Color(0xFFF3F7EA);
  static const Color darkTextSecondary = Color(0xFFA5B498);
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
