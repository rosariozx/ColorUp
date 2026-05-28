import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import 'app_card.dart';

/// Clean Slate Wi-Fi error state: icon, message, Retry button.
class WifiErrorPanel extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final String? retryLabel;
  const WifiErrorPanel({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return AppCard(
      child: Column(
        children: <Widget>[
          Icon(Icons.wifi_off, color: palette.loss, size: 36),
          const SizedBox(height: 10),
          Text(
            message,
            style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('wifiRetry'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 16),
            label: Text(retryLabel ?? AppLocalizations.of(context).buttonRetry),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: theme.colorScheme.primary),
              foregroundColor: theme.colorScheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
            ),
          ),
        ],
      ),
    );
  }
}
