import 'package:flutter/material.dart';

/// Non-Material tokens that ride alongside [ThemeData] via [ThemeExtension].
/// Read with `Theme.of(context).extension<AppPalette>()!`.
class AppPalette extends ThemeExtension<AppPalette> {
  final Color win;
  final Color loss;
  final Color muted;
  final Color border;
  final Color surfaceAlt;

  const AppPalette({
    required this.win,
    required this.loss,
    required this.muted,
    required this.border,
    required this.surfaceAlt,
  });

  @override
  AppPalette copyWith({
    Color? win,
    Color? loss,
    Color? muted,
    Color? border,
    Color? surfaceAlt,
  }) {
    return AppPalette(
      win: win ?? this.win,
      loss: loss ?? this.loss,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      win: Color.lerp(win, other.win, t)!,
      loss: Color.lerp(loss, other.loss, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
    );
  }
}
