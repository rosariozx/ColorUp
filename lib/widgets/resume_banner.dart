import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../theme/app_palette.dart';

/// Hub's resume-active-room card. Accent-soft tinted, 35%-alpha accent
/// border, pulsing green dot, "RESUME" label + room code + N-players meta.
class ResumeBanner extends StatefulWidget {
  final String code;
  final int playerCount;
  final VoidCallback onTap;

  const ResumeBanner({
    super.key,
    required this.code,
    required this.playerCount,
    required this.onTap,
  });

  @override
  State<ResumeBanner> createState() => _ResumeBannerState();
}

class _ResumeBannerState extends State<ResumeBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final accentSoft = Color.alphaBlend(
      theme.colorScheme.primary.withValues(alpha: 0.12),
      theme.colorScheme.surface,
    );
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: accentSoft,
          border: Border.all(
            color: theme.colorScheme.primary.withValues(alpha: 0.35),
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: <Widget>[
            AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) {
                final v = _ctrl.value.clamp(0.0, 1.0);
                return Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: palette.win,
                    shape: BoxShape.circle,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: palette.win.withValues(alpha: 0.40 * (1 - v)),
                        blurRadius: 0,
                        spreadRadius: 7 * v,
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    strings.resumeLabel,
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.0,
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    strings.resumeTitle(widget.code),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    strings.resumeMeta(widget.playerCount),
                    style: TextStyle(fontSize: 11.5, color: palette.muted),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              size: 22,
              color: theme.colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}
