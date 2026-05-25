import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_text.dart';

void main() {
  test('font families map to the bundled brand fonts', () {
    expect(AppText.display.fontFamily, 'SpaceGrotesk');
    expect(AppText.title.fontFamily, 'SpaceGrotesk');
    expect(AppText.body.fontFamily, 'Inter');
    expect(AppText.label.fontFamily, 'Inter');
    expect(AppText.mono.fontFamily, 'SpaceMono');
  });

  test('mono uses tabular figures for aligned money/codes', () {
    expect(AppText.mono.fontFeatures, contains(const FontFeature.tabularFigures()));
  });

  test('textTheme is built for a given ink color', () {
    final theme = AppText.textTheme(const Color(0xFF0F172A));
    expect(theme.bodyMedium!.color, const Color(0xFF0F172A));
    expect(theme.bodyMedium!.fontFamily, 'Inter');
  });
}
