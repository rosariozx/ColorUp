import 'package:flutter/material.dart';

/// Clean Slate semantic color tokens (light / dark).
/// Locked in docs/superpowers/specs/2026-05-24-ui-polish-backlog.md.
class AppColors {
  AppColors._();

  // Light
  static const Color bgLight = Color(0xFFFAFBFD);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceAltLight = Color(0xFFF1F4F9);
  static const Color borderLight = Color(0xFFE6EAF0);
  static const Color accentLight = Color(0xFF5B5BD6);
  static const Color inkLight = Color(0xFF0F172A);
  static const Color mutedLight = Color(0xFF64748B);
  static const Color winLight = Color(0xFF079669);
  static const Color lossLight = Color(0xFFE11D48);

  // Dark
  static const Color bgDark = Color(0xFF0E1117);
  static const Color surfaceDark = Color(0xFF161B26);
  static const Color surfaceAltDark = Color(0xFF1E2533);
  static const Color borderDark = Color(0xFF2A3242);
  static const Color accentDark = Color(0xFF818CF8);
  static const Color inkDark = Color(0xFFE8ECF4);
  static const Color mutedDark = Color(0xFF94A3B8);
  static const Color winDark = Color(0xFF34D399);
  static const Color lossDark = Color(0xFFFB7185);
}
