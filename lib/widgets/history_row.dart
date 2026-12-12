import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../services/group_status.dart';
import '../services/result_view.dart';
import '../theme/app_palette.dart';
import 'calendar_tile.dart';

/// One row in the History list. Calendar tile leading, winner spotlight in
/// the middle, accent-soft pot pill trailing. All-square rooms render a
/// quiet "All square" line + neutral pill (no winner to celebrate).
class HistoryRow extends StatelessWidget {
  final Room room;
  final VoidCallback onTap;
  final GameMark mark;

  const HistoryRow({
    super.key,
    required this.room,
    required this.onTap,
    this.mark = GameMark.none,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final symbol = room.config.currencySymbol;
    final summary = resultSummary(room);
    final settledDate = (room.settledAt ?? room.createdAt).toLocal();

    final String potText =
        '${symbol.glyph}${summary.potMoney.toStringAsFixed(0)}';
    final Color pillBg = summary.allSquare
        ? palette.surfaceAlt
        : Color.alphaBlend(
            theme.colorScheme.primary.withValues(alpha: 0.10),
            theme.colorScheme.surface,
          );
    final Color pillFg =
        summary.allSquare ? palette.muted : theme.colorScheme.primary;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            CalendarTile(date: settledDate),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (summary.allSquare)
                    Text(
                      t.headerAllSquare,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                        color: palette.muted,
                      ),
                    )
                  else
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            summary.winner!.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatSigned(summary.winner!.netMoney, symbol),
                          style: TextStyle(
                            fontFamily: 'DMMono',
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            letterSpacing: -0.4,
                            color: palette.win,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 5),
                  Text(
                    '${summary.playerCount} players · #${room.code}',
                    style: TextStyle(fontSize: 12, color: palette.muted),
                  ),
                ],
              ),
            ),
            if (mark != GameMark.none) ...<Widget>[
              const SizedBox(width: 8),
              _markIcon(t, palette),
            ],
            const SizedBox(width: 12),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(999),
                border: summary.allSquare
                    ? Border.all(color: palette.border)
                    : null,
              ),
              child: Text(
                potText,
                style: TextStyle(
                  fontFamily: 'DMMono',
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  letterSpacing: -0.3,
                  color: pillFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _markIcon(AppLocalizations t, AppPalette palette) {
    switch (mark) {
      case GameMark.pending:
        return Tooltip(
          message: t.groupMarkPending,
          child: Icon(Icons.cloud_upload_outlined,
              size: 18, color: palette.muted),
        );
      case GameMark.hostedElsewhere:
        return Tooltip(
          message: t.groupMarkHostedElsewhere,
          child: Icon(Icons.warning_amber_rounded,
              size: 18, color: palette.loss),
        );
      case GameMark.invalid:
        return Tooltip(
          message: t.groupMarkInvalid,
          child: Icon(Icons.error_outline, size: 18, color: palette.loss),
        );
      case GameMark.none:
        return const SizedBox.shrink();
    }
  }
}
