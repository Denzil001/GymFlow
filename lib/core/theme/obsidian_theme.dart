import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Obsidian Precision design tokens matching the Stitch GYMFLOW theme.
class ObsidianColors {
  ObsidianColors._();

  static const Color surfaceBase = Color(0xFF0C0C0C);
  static const Color surface = Color(0xFF131313);
  static const Color surfaceSubtle = Color(0xFF141414);
  static const Color surfaceElevated = Color(0xFF191919);
  static const Color surfaceContainerLow = Color(0xFF1C1B1B);
  static const Color surfaceContainer = Color(0xFF201F1F);
  static const Color surfaceContainerHigh = Color(0xFF2A2A2A);
  static const Color surfaceBorder = Color(0xFF262626);
  static const Color surfaceBorderSubtle = Color(0xFF1C1C1C);

  static const Color primary = Color(0xFFFFFFFF);
  static const Color onPrimary = Color(0xFF2F3131);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFC4C7C8);
  static const Color textMuted = Color(0xFFA7A8AA);
  static const Color textDisabled = Color(0xFF4D4E50);

  // Semantic status accents
  static const Color success = Color(0xFF34D399);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFFFB4AB);
  static const Color errorContainer = Color(0xFF93000A);
}

class ObsidianThemeConfig {
  ObsidianThemeConfig._();
  static bool useGoogleFonts = false;
}

ThemeData buildObsidianTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  final bodyText = (ObsidianThemeConfig.useGoogleFonts
          ? GoogleFonts.hankenGroteskTextTheme(base.textTheme)
          : base.textTheme)
      .apply(
    bodyColor: ObsidianColors.textPrimary,
    displayColor: ObsidianColors.textPrimary,
  );

  return base.copyWith(
    scaffoldBackgroundColor: ObsidianColors.surface,
    colorScheme: const ColorScheme.dark(
      surface: ObsidianColors.surface,
      primary: ObsidianColors.primary,
      onPrimary: ObsidianColors.onPrimary,
      secondary: ObsidianColors.textSecondary,
      error: ObsidianColors.error,
      onError: Color(0xFF690005),
      outline: ObsidianColors.surfaceBorder,
    ),
    textTheme: bodyText,
    cardTheme: CardThemeData(
      color: ObsidianColors.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: ObsidianColors.surfaceBorder),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ObsidianColors.surfaceBase,
      hintStyle: ObsidianThemeConfig.useGoogleFonts
          ? GoogleFonts.hankenGrotesk(color: ObsidianColors.textDisabled, fontSize: 14)
          : const TextStyle(color: ObsidianColors.textDisabled, fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: ObsidianColors.surfaceBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: ObsidianColors.surfaceBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: ObsidianColors.primary),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    dividerColor: ObsidianColors.surfaceBorder,
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: ObsidianColors.surfaceContainerHigh,
      contentTextStyle: TextStyle(color: ObsidianColors.textPrimary),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

TextStyle monoStyle({
  double size = 12,
  FontWeight weight = FontWeight.w500,
  Color color = ObsidianColors.textPrimary,
  double? letterSpacing,
}) {
  if (!ObsidianThemeConfig.useGoogleFonts) {
    return TextStyle(
      fontFamily: 'monospace',
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }
  return GoogleFonts.spaceGrotesk(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: letterSpacing,
  );
}
