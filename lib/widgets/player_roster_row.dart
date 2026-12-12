import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../theme/app_palette.dart';
import 'buy_in_pill.dart';

/// A single roster row on the Host screen: name (+ buy-in pill when submitted,
/// + optional HOST badge) + status + (signed net when submitted), with a ⋯
/// admin menu (Edit numbers / Remove). Tapping the row itself edits.
class PlayerRosterRow extends StatelessWidget {
  final Player player;
  final RoomConfig config;
  final bool isHost;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  const PlayerRosterRow({
    super.key,
    required this.player,
    required this.config,
    required this.onEdit,
    required this.onRemove,
    this.isHost = false,
  });

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final PlayerSubmission? s = player.submission;
    final bool absent = s != null && s.markedAbsent;

    String sub;
    double? net;
    if (s == null) {
      sub = t.statusWaiting;
    } else if (absent) {
      sub = t.statusAbsent;
    } else {
      sub = t.rosterRowChips(s.remainingChips);
      net = (s.remainingChips - s.buyInCount * config.startingAmount) /
          config.chipsPerUnit;
    }

    // The transparent Material keeps the ink splash above the card's fill.
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            player.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: absent
                                  ? palette.muted
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (s != null && !absent) ...<Widget>[
                          const SizedBox(width: 6),
                          BuyInPill(count: s.buyInCount),
                        ],
                        if (isHost) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: Color.alphaBlend(
                                theme.colorScheme.primary
                                    .withValues(alpha: 0.12),
                                theme.colorScheme.surface,
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              t.badgeHost,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(sub,
                        style: TextStyle(fontSize: 11, color: palette.muted)),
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
                  if (v == 'remove') onRemove();
                },
                itemBuilder: (context) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Text(t.menuEditNumbers),
                  ),
                  PopupMenuItem<String>(
                    value: 'remove',
                    child: Text(t.menuRemove),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
