import 'package:flutter/services.dart';

/// Semantic haptics. Core Flutter exposes only impact + selection, so
/// [success]/[warning] are approximated by stacking core impacts. Call sites
/// stay semantic (`AppHaptics.commit()`), so the bodies can be swapped for a
/// richer package later.
class AppHaptics {
  AppHaptics._();

  /// Light taps: buttons, toggles, keypad, tab/sheet selection.
  static Future<void> select() => HapticFeedback.selectionClick();

  /// Something arrived (a guest joined/submitted, QR resolved).
  static Future<void> arrive() => HapticFeedback.lightImpact();

  /// Committing an action: Create room, Settle, Submit.
  static Future<void> commit() => HapticFeedback.mediumImpact();

  /// Positive resolution: chips balanced, settlement complete, share saved.
  static Future<void> success() async {
    await HapticFeedback.lightImpact();
    await Future<void>.delayed(const Duration(milliseconds: 90));
    await HapticFeedback.lightImpact();
  }

  /// Problem: off-by-N override, Wi-Fi drop, validation error.
  static Future<void> warning() async {
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 110));
    await HapticFeedback.lightImpact();
  }
}
