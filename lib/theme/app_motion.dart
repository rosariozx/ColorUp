import 'package:flutter/material.dart';

/// Shared motion tokens. Durations honor the OS "Reduce Motion" setting via
/// [of]: when animations are disabled it returns [Duration.zero] so callers
/// can stay one-liners.
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 120);
  static const Duration base = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 320);
  static const Curve curve = Curves.easeOutCubic;

  static Duration of(BuildContext context, Duration d) {
    final bool reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return reduce ? Duration.zero : d;
  }
}
