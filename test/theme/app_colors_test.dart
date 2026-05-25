import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_colors.dart';

void main() {
  test('light tokens match the locked palette', () {
    expect(AppColors.bgLight, const Color(0xFFFAFBFD));
    expect(AppColors.surfaceLight, const Color(0xFFFFFFFF));
    expect(AppColors.accentLight, const Color(0xFF5B5BD6));
    expect(AppColors.inkLight, const Color(0xFF0F172A));
    expect(AppColors.winLight, const Color(0xFF079669));
    expect(AppColors.lossLight, const Color(0xFFE11D48));
  });

  test('dark tokens match the locked palette', () {
    expect(AppColors.bgDark, const Color(0xFF0E1117));
    expect(AppColors.surfaceDark, const Color(0xFF161B26));
    expect(AppColors.accentDark, const Color(0xFF818CF8));
    expect(AppColors.inkDark, const Color(0xFFE8ECF4));
    expect(AppColors.winDark, const Color(0xFF34D399));
    expect(AppColors.lossDark, const Color(0xFFFB7185));
  });
}
