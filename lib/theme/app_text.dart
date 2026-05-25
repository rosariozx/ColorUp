import 'dart:ui';
import 'package:flutter/material.dart';

/// Clean Slate type styles. Space Grotesk for display/titles, Inter for
/// body/labels, Space Mono (tabular) for money & codes.
class AppText {
  AppText._();

  static const TextStyle display =
      TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, letterSpacing: -0.5);
  static const TextStyle title =
      TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w600);
  static const TextStyle body =
      TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w400);
  static const TextStyle label =
      TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500);
  static const TextStyle mono = TextStyle(
    fontFamily: 'SpaceMono',
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  /// A [TextTheme] whose text is tinted [ink] and uses Inter for the standard
  /// text slots (titles get Space Grotesk).
  static TextTheme textTheme(Color ink) {
    return TextTheme(
      displayLarge: display.copyWith(color: ink),
      displayMedium: display.copyWith(color: ink),
      headlineSmall: title.copyWith(color: ink),
      titleLarge: title.copyWith(color: ink),
      titleMedium: title.copyWith(color: ink),
      bodyLarge: body.copyWith(color: ink),
      bodyMedium: body.copyWith(color: ink),
      bodySmall: body.copyWith(color: ink),
      labelLarge: label.copyWith(color: ink),
      labelMedium: label.copyWith(color: ink),
    );
  }
}
