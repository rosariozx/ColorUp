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
/// swipe left to reveal Remove.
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

    // An opaque Material hides the Remove button and carries the ink splash.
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

    return _SwipeToReveal(
      actionLabel: t.menuRemove,
      onAction: onRemove,
      child: row,
    );
  }
}

/// A left swipe on [child] uncovers a button to its right. Nothing happens until the button
/// is tapped; tapping the row or anywhere else shuts it.
class _SwipeToReveal extends StatefulWidget {
  final String actionLabel;
  final FutureOr<void> Function() onAction;
  final Widget child;
  const _SwipeToReveal({
    required this.actionLabel,
    required this.onAction,
    required this.child,
  });

  @override
  State<_SwipeToReveal> createState() => _SwipeToRevealState();
}

class _SwipeToRevealState extends State<_SwipeToReveal>
    with SingleTickerProviderStateMixin {
  static const double _width = 88;
  static const double _flingSpeed = 300;

  /// 0 is closed, 1 shows the whole button.
  late final AnimationController _open = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 200));

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  void _close() => _open.animateTo(0, curve: Curves.easeOut);

  void _onDragEnd(DragEndDetails details) {
    final double speed = details.primaryVelocity ?? 0;
    final bool open =
        speed.abs() > _flingSpeed ? speed < 0 : _open.value > 0.5;
    _open.animateTo(open ? 1 : 0, curve: Curves.easeOut);
  }

  Future<void> _act() async {
    _close();
    await widget.onAction();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return Semantics(
      // Screen readers can't swipe the row open; give them the same action.
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        CustomSemanticsAction(label: widget.actionLabel): _act,
      },
      child: TapRegion(
        onTapOutside: (_) {
          if (!_open.isDismissed) _close();
        },
        child: GestureDetector(
          onHorizontalDragUpdate: (d) =>
              _open.value -= (d.primaryDelta ?? 0) / _width,
          onHorizontalDragEnd: _onDragEnd,
          child: AnimatedBuilder(
            animation: _open,
            builder: (context, child) {
              final bool shut = _open.value == 0;
              return Stack(
                children: <Widget>[
                  if (!shut)
                    Positioned(
                      top: 0,
                      bottom: 0,
                      right: 0,
                      width: _width,
                      child: Material(
                        color: palette.loss,
                        child: InkWell(
                          key: const Key('rowRemove'),
                          onTap: _act,
                          child: Center(
                            child: Text(widget.actionLabel,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                    ),
                  // The row narrows rather than sliding off, so the name
                  // stays readable beside the button.
                  Padding(
                    padding: EdgeInsets.only(right: _open.value * _width),
                    // While open, a tap on the row only shuts it.
                    child: GestureDetector(
                      onTap: shut ? null : _close,
                      child: AbsorbPointer(absorbing: !shut, child: child),
                    ),
                  ),
                ],
              );
            },
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
