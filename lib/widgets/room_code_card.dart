import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import 'app_card.dart';

/// The compact stand-in for [HostHero] once players are in the room: room code
/// and config, with the QR one tap away.
class RoomCodeCard extends StatelessWidget {
  final String code;
  final String configLabel;
  final VoidCallback onShowQr;

  const RoomCodeCard({
    super.key,
    required this.code,
    required this.configLabel,
    required this.onShowQr,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final AppLocalizations t = AppLocalizations.of(context);

    return AppCard(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  t.roomLabel,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                    color: palette.muted,
                  ),
                ),
                Text(
                  code,
                  style: const TextStyle(
                    fontFamily: 'DMMono',
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 4,
                  ),
                ),
                Text(configLabel,
                    style: TextStyle(fontSize: 11, color: palette.muted)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            key: const Key('showQr'),
            onPressed: onShowQr,
            icon: const Icon(Icons.qr_code_2, size: 18),
            label: Text(t.buttonShowQr),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: palette.border),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11)),
            ),
          ),
        ],
      ),
    );
  }
}
