import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_palette.dart';
import 'app_text.dart';

/// Builds the light and dark [ThemeData] from Clean Slate tokens.
class AppTheme {
  AppTheme._();

  static final ThemeData light = _build(
    brightness: Brightness.light,
    bg: AppColors.bgLight,
    surface: AppColors.surfaceLight,
    surfaceAlt: AppColors.surfaceAltLight,
    border: AppColors.borderLight,
    accent: AppColors.accentLight,
    onAccent: Colors.white,
    ink: AppColors.inkLight,
    muted: AppColors.mutedLight,
    win: AppColors.winLight,
    loss: AppColors.lossLight,
  );

  static final ThemeData dark = _build(
    brightness: Brightness.dark,
    bg: AppColors.bgDark,
    surface: AppColors.surfaceDark,
    surfaceAlt: AppColors.surfaceAltDark,
    border: AppColors.borderDark,
    accent: AppColors.accentDark,
    onAccent: const Color(0xFF0B0F18),
    ink: AppColors.inkDark,
    muted: AppColors.mutedDark,
    win: AppColors.winDark,
    loss: AppColors.lossDark,
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color bg,
    required Color surface,
    required Color surfaceAlt,
    required Color border,
    required Color accent,
    required Color onAccent,
    required Color ink,
    required Color muted,
    required Color win,
    required Color loss,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      surface: surface,
      onSurface: ink,
      error: loss,
      onError: Colors.white,
      outline: border,
      surfaceContainerHighest: surfaceAlt,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      textTheme: AppText.textTheme(ink),
      fontFamily: 'Inter',
      extensions: <ThemeExtension<dynamic>>[
        AppPalette(
          win: win,
          loss: loss,
          muted: muted,
          border: border,
          surfaceAlt: surfaceAlt,
        ),
      ],
    );
  }
}
