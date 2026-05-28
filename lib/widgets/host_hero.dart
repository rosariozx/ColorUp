import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import '../widgets/app_card.dart';

/// The Host screen hero: permanent room code + QR with Copy/Share actions, a
/// config pill, and a "ready to scan" connection chip.
class HostHero extends StatelessWidget {
  final String code;
  final String joinUrl;
  final String configLabel;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  const HostHero({
    super.key,
    required this.code,
    required this.joinUrl,
    required this.configLabel,
    required this.onCopy,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final AppLocalizations t = AppLocalizations.of(context);

    return AppCard(
      child: Column(
        children: <Widget>[
          Text(
            t.scanToJoinRoom,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            code,
            style: theme.textTheme.displayMedium?.copyWith(
              fontFamily: 'DMMono',
              fontSize: 44,
              letterSpacing: 10,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: QrImageView(
              data: joinUrl,
              version: QrVersions.auto,
              size: 150,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  key: const Key('heroCopy'),
                  onPressed: onCopy,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: palette.border),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                  ),
                  child: Text(t.copyLink),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('heroShare'),
                  onPressed: onShare,
                  icon: const Icon(Icons.ios_share, size: 16),
                  label: Text(t.shareLabel),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.primary,
                    side: BorderSide(color: theme.colorScheme.primary),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(configLabel,
                style: TextStyle(fontSize: 11.5, color: palette.muted)),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: palette.win,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                t.readyToScan,
                style: TextStyle(fontSize: 11, color: palette.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
