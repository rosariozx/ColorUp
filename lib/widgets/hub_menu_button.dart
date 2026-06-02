import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

enum HubMenuVariant { primary, outline, disabled }

/// Single Hub menu button. Three variants:
///   - primary: accent-filled, soft accent shadow (Create)
///   - outline: surface fill + 1.5px border (History)
///   - disabled: surfaceAlt fill + 1.5px solid border, onTap suppressed (Join)
class HubMenuButton extends StatelessWidget {
  final String label;
  final HubMenuVariant variant;
  final VoidCallback onTap;
  final IconData? icon;

  const HubMenuButton({
    super.key,
    required this.label,
    required this.variant,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final disabled = variant == HubMenuVariant.disabled;
    final Color bg;
    final Color fg;
    final Border? border;
    List<BoxShadow>? shadow;
    switch (variant) {
      case HubMenuVariant.primary:
        bg = theme.colorScheme.primary;
        fg = theme.colorScheme.onPrimary;
        border = null;
        shadow = <BoxShadow>[
          BoxShadow(
            color: theme.colorScheme.primary.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];
        break;
      case HubMenuVariant.outline:
        bg = theme.colorScheme.surface;
        fg = theme.colorScheme.onSurface;
        border = Border.all(color: palette.border, width: 1.5);
        break;
      case HubMenuVariant.disabled:
        bg = palette.surfaceAlt;
        fg = palette.muted;
        border = Border.all(color: palette.border, width: 1.5);
        break;
    }
    return SizedBox(
      width: double.infinity,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            color: bg,
            border: border,
            borderRadius: BorderRadius.circular(14),
            boxShadow: shadow,
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 20, color: fg),
                  const SizedBox(width: 10),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                    letterSpacing: 0.3,
                    color: fg,
                  ),
                ),
                // Balancing spacer equal to the icon + gap width on the left,
                // so the label stays dead-centered in the button while the
                // icon hangs out to its left.
                if (icon != null) const SizedBox(width: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
