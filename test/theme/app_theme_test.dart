import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_colors.dart';
import 'package:colorup/theme/app_palette.dart';
import 'package:colorup/theme/app_theme.dart';

void main() {
  test('light theme maps tokens onto ColorScheme + palette', () {
    final t = AppTheme.light;
    expect(t.brightness, Brightness.light);
    expect(t.colorScheme.primary, AppColors.accentLight);
    expect(t.scaffoldBackgroundColor, AppColors.bgLight);
    expect(t.colorScheme.surface, AppColors.surfaceLight);
    final palette = t.extension<AppPalette>()!;
    expect(palette.win, AppColors.winLight);
    expect(palette.loss, AppColors.lossLight);
  });

  test('dark theme maps tokens onto ColorScheme + palette', () {
    final t = AppTheme.dark;
    expect(t.brightness, Brightness.dark);
    expect(t.colorScheme.primary, AppColors.accentDark);
    expect(t.scaffoldBackgroundColor, AppColors.bgDark);
    final palette = t.extension<AppPalette>()!;
    expect(palette.win, AppColors.winDark);
  });
}
