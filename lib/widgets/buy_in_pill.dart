import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import 'chip_mark.dart';

ChipMark _smallMark(ThemeData theme, AppPalette palette, double size) {
  final Color primary = theme.colorScheme.primary;
  return ChipMark(
    size: size,
    rimColor: primary,
    rimAltColor: Color.lerp(primary, theme.colorScheme.surface, 0.55)!,
    faceColor: primary,
    cutColor: palette.surfaceAlt,
  );
}

/// A small chip + count pill showing how many times a player bought in.
/// 0-1 buy-ins read neutral; 2+ are accented.
class BuyInPill extends StatelessWidget {
  final int count;
  final double fontSize;
  const BuyInPill({super.key, required this.count, this.fontSize = 11});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final bool accent = count >= 2;
    final Color fill = accent
        ? theme.colorScheme.primary.withValues(alpha: 0.12)
        : palette.surfaceAlt;
    final Color textColor = accent ? theme.colorScheme.primary : palette.muted;
    return Semantics(
      label: AppLocalizations.of(context).buyInCount(count),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
              horizontal: fontSize * 0.55, vertical: fontSize * 0.2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _smallMark(theme, palette, fontSize),
              SizedBox(width: fontSize * 0.3),
              Text('$count',
                  style: TextStyle(
                      fontFamily: 'DMMono',
                      fontWeight: accent ? FontWeight.w600 : FontWeight.w500,
                      fontSize: fontSize,
                      color: textColor)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Legend explaining the chip pill next to the standings header.
class BuyInsLegend extends StatelessWidget {
  final double fontSize;
  const BuyInsLegend({super.key, this.fontSize = 11});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _smallMark(theme, palette, fontSize),
        SizedBox(width: fontSize * 0.3),
        Text(AppLocalizations.of(context).buyInsLegend,
            style: TextStyle(fontSize: fontSize, color: palette.muted)),
      ],
    );
  }
}
