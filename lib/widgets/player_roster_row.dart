import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../theme/app_palette.dart';
import 'buy_in_pill.dart';

/// A single roster row on the Host screen: name (+ buy-in pill when submitted,
/// + optional HOST badge) + status + (signed net when submitted). Tap to edit,
/// swipe left to remove.
class PlayerRosterRow extends StatelessWidget {
  final Player player;
  final RoomConfig config;
  final bool isHost;
  final VoidCallback onEdit;
  final FutureOr<void> Function() onRemove;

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

    // An opaque Material hides the swipe background and carries the ink splash.
    final Widget row = Material(
      color: theme.colorScheme.surface,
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
            ],
          ),
        ),
      ),
    );

    return Semantics(
      // Screen readers can't swipe-to-dismiss; give them the same action.
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        CustomSemanticsAction(label: t.menuRemove): () => _confirmRemove(context),
      },
      child: Dismissible(
        key: ValueKey<String>('swipe-${player.name}'),
        direction: DismissDirection.endToStart,
        // The host screen drops the row once the repository has removed the
        // player, so the Dismissible itself never completes the dismissal.
        confirmDismiss: (_) async {
          await _confirmRemove(context);
          return false;
        },
        background: Container(
          color: palette.loss,
          alignment: AlignmentDirectional.centerEnd,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.delete_outline, size: 18, color: Colors.white),
              const SizedBox(width: 6),
              Text(t.menuRemove,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        child: row,
      ),
    );
  }

  /// Removes the player, asking first if they have numbers to lose.
  Future<void> _confirmRemove(BuildContext context) async {
    if (player.submission != null) {
      final AppLocalizations t = AppLocalizations.of(context);
      final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
      final bool? remove = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(t.dialogRemoveTitle(player.name)),
          content: Text(t.dialogRemoveBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(t.buttonCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: palette.loss),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(t.menuRemove),
            ),
          ],
        ),
      );
      if (remove != true) return;
    }
    await onRemove();
  }
}
