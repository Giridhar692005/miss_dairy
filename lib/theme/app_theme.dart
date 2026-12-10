import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';

class AppColors {
  static const Color paper = Color(0xFFF6EEDC);
  static const Color paperDark = Color(0xFFEFE4C8);
  static const Color ink = Color(0xFF3B2A1E);
  static const Color inkLight = Color(0xFF7A6652);
  static const Color leather = Color(0xFF7B4B2A);
  static const Color line = Color(0xFFD8CBAE);
  static const Color red = Color(0xFF9E3B2E);
}

class AppTheme {
  // Handwriting font for diary text. Kalam supports Hindi as well as English.
  static TextStyle handwriting({
    double size = 20,
    Color color = AppColors.ink,
    FontWeight weight = FontWeight.normal,
  }) {
    return GoogleFonts.kalam(fontSize: size, color: color, fontWeight: weight);
  }

  // Serif font for titles and dates
  static TextStyle heading({double size = 24, Color color = AppColors.ink}) {
    return GoogleFonts.lora(
      fontSize: size,
      color: color,
      fontWeight: FontWeight.w600,
    );
  }

  static ThemeData build() {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.paper,
      colorScheme: const ColorScheme.light(
        primary: AppColors.leather,
        onPrimary: AppColors.paper,
        surface: AppColors.paper,
        onSurface: AppColors.ink,
      ),
    );
  }
}