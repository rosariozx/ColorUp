import 'package:flutter/material.dart';
import '../format.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../theme/app_palette.dart';

/// A single roster row on the Host screen: name + status + (signed net when
/// submitted), with a ⋯ admin menu (Edit numbers / Mark absent).
class PlayerRosterRow extends StatelessWidget {
  final Player player;
  final RoomConfig config;
  final VoidCallback onEdit;
  final VoidCallback onAbsent;

  const PlayerRosterRow({
    super.key,
    required this.player,
    required this.config,
    required this.onEdit,
    required this.onAbsent,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final PlayerSubmission? s = player.submission;
    final bool absent = s != null && s.markedAbsent;

    String sub;
    double? net;
    if (s == null) {
      sub = 'Waiting'; // TODO(i18n)
    } else if (absent) {
      sub = 'Absent'; // TODO(i18n)
    } else {
      sub = '${s.buyInCount} buy-in(s) · ${s.remainingChips} chips'; // TODO(i18n)
      net = (s.remainingChips - s.buyInCount * config.startingAmount) /
          config.chipsPerUnit;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  player.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: absent ? palette.muted : theme.colorScheme.onSurface,
                  ),
                ),
                Text(sub, style: TextStyle(fontSize: 11, color: palette.muted)),
              ],
            ),
          ),
          if (net != null)
            Text(
              formatSigned(net, config.currencySymbol),
              style: TextStyle(
                fontFamily: 'DMMono',
                fontWeight: FontWeight.w600,
                color: net >= 0 ? palette.win : palette.loss,
              ),
            ),
          PopupMenuButton<String>(
            key: const Key('rowMenu'),
            icon: Icon(Icons.more_horiz, color: palette.muted),
            onSelected: (v) {
              if (v == 'edit') onEdit();
              if (v == 'absent') onAbsent();
            },
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'edit',
                child: Text('Edit numbers'), // TODO(i18n)
              ),
              if (!absent)
                const PopupMenuItem<String>(
                  value: 'absent',
                  child: Text('Mark absent'), // TODO(i18n)
                ),
            ],
          ),
        ],
      ),
    );
  }
}
