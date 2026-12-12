import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../services/result_view.dart';
import '../theme/app_palette.dart';
import 'app_card.dart';
import 'buy_in_pill.dart';
import 'chip_mark.dart';
import 'standing_row.dart';

class ResultBody extends StatelessWidget {
  final Room room;
  const ResultBody({super.key, required this.room});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final symbol = room.config.currencySymbol;
    final cards = buildResultCards(room);
    final summary = resultSummary(room);
    final transfers = room.settlement!.transfers;
    final double maxAbs = cards.fold<double>(
        0, (m, c) => c.netMoney.abs() > m ? c.netMoney.abs() : m);
    final String dateLabel = _formatDate(room.createdAt.toLocal());
    final String configLabel = t.configPillLabel(
        room.config.startingAmount,
        '${symbol.glyph}${(room.config.startingAmount / room.config.chipsPerUnit).toStringAsFixed(0)}');

    return ListView(
      padding: const EdgeInsets.all(16),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: <Widget>[
        // ✓ header
        Center(
          child: Column(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: palette.win, shape: BoxShape.circle),
                child: const Icon(Icons.check, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(t.headerAllSettled,
                  style: theme.textTheme.headlineSmall),
              const SizedBox(height: 2),
              Text('${t.resultRoomLabel(room.code)} · $dateLabel · $configLabel',
                  style: TextStyle(fontSize: 12.5, color: palette.muted)),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (summary.allSquare) ...<Widget>[
          AppCard(
            child: Column(
              children: <Widget>[
                Text(t.headerAllSquare, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(t.allSquareSubtitle,
                    style: TextStyle(color: palette.muted), textAlign: TextAlign.center),
              ],
            ),
          ),
        ] else ...<Widget>[
          // 🏆 winner banner
          if (summary.winner != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: <Color>[theme.colorScheme.primary,
                        Color.lerp(theme.colorScheme.primary, Colors.white, 0.25)!]),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: <Widget>[
                  const Text('🏆', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(t.labelBiggestWinner,
                            style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        Text(summary.winner!.name,
                            style: const TextStyle(
                                color: Colors.white,
                                fontFamily: 'PlusJakartaSans',
                                fontWeight: FontWeight.w700,
                                fontSize: 17)),
                      ],
                    ),
                  ),
                  Text(formatSigned(summary.winner!.netMoney, symbol),
                      style: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'DMMono',
                          fontWeight: FontWeight.w700,
                          fontSize: 17)),
                ],
              ),
            ),
          const SizedBox(height: 8),
          // superlatives
          Row(
            children: <Widget>[
              if (summary.biggestLoss != null)
                Expanded(
                  child: _Superlative(
                    leading: const Text('💸'),
                    label: t.labelRoughNight,
                    value: '${summary.biggestLoss!.name} ${formatSigned(summary.biggestLoss!.netMoney, symbol)}',
                  ),
                ),
              if (summary.biggestLoss != null && summary.mostBuyInsName != null)
                const SizedBox(width: 8),
              if (summary.mostBuyInsName != null)
                Expanded(
                  child: _Superlative(
                    leading: ChipMark(
                      size: 16,
                      rimColor: theme.colorScheme.primary,
                      rimAltColor: Color.lerp(
                          theme.colorScheme.primary, theme.colorScheme.surface, 0.55)!,
                      faceColor: theme.colorScheme.primary,
                      cutColor: palette.surfaceAlt,
                    ),
                    label: t.labelMostBuyIns,
                    value: '${summary.mostBuyInsName} ×${summary.mostBuyIns}',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // stats row — IntrinsicHeight so all three boxes match the tallest;
          // each _Stat centers its content vertically so columns with no sub
          // (e.g. Players) don't look empty at the bottom.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: _Stat(label: t.statPot, value: '${summary.potChips}', sub: formatMoney(summary.potMoney, symbol))),
                const SizedBox(width: 8),
                Expanded(child: _Stat(label: t.statPlayers, value: '${summary.playerCount}', sub: '')),
                const SizedBox(width: 8),
                Expanded(child: _Stat(label: t.statTransfers, value: '${summary.transferCount}', sub: '')),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // standings
          Row(
            children: <Widget>[
              Text(t.sectionStandings, style: theme.textTheme.titleMedium),
              const Spacer(),
              const BuyInsLegend(),
            ],
          ),
          const SizedBox(height: 6),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < cards.length; i++) ...<Widget>[
                  if (i > 0) Divider(height: 1, color: palette.border),
                  StandingRow(
                    rank: i + 1,
                    card: cards[i],
                    symbol: symbol,
                    maxAbsNet: maxAbs,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          // settle up
          Text(t.sectionSettleUp, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < transfers.length; i++) ...<Widget>[
                  if (i > 0) Divider(height: 1, color: palette.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text('${transfers[i].from} → ${transfers[i].to}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w500, fontSize: 15)),
                        ),
                        Text(formatMoney(transfers[i].amount, symbol),
                            style: const TextStyle(
                                fontFamily: 'DMMono',
                                fontWeight: FontWeight.w700,
                                fontSize: 15)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (room.settlement!.adjustmentChips != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(t.adjustmentNote(room.settlement!.adjustmentChips!),
                style: TextStyle(
                    fontStyle: FontStyle.italic, fontSize: 13, color: palette.muted),
                textAlign: TextAlign.center),
          ],
        ],
      ],
    );
  }

  static String _formatDate(DateTime d) {
    final String mm = d.month.toString().padLeft(2, '0');
    final String dd = d.day.toString().padLeft(2, '0');
    final String hh = d.hour.toString().padLeft(2, '0');
    final String min = d.minute.toString().padLeft(2, '0');
    return '$mm/$dd $hh:$min';
  }
}

class _Superlative extends StatelessWidget {
  final Widget leading;
  final String label;
  final String value;
  const _Superlative({required this.leading, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: <Widget>[
          leading,
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: TextStyle(fontSize: 10.5, color: palette.muted)),
                Text(value,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  const _Stat({required this.label, required this.value, required this.sub});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    // The parent Row wraps us in IntrinsicHeight so every box matches the
    // tallest; centering the column keeps a stat with no `sub` (Players)
    // visually balanced in the middle of its box.
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(label.toUpperCase(),
              style: TextStyle(
                  fontSize: 10.5, letterSpacing: 0.9, color: palette.muted)),
          const SizedBox(height: 3),
          Text(value,
              style: const TextStyle(
                  fontFamily: 'DMMono', fontWeight: FontWeight.w700, fontSize: 19)),
          if (sub.isNotEmpty) ...<Widget>[
            const SizedBox(height: 1),
            Text(sub, style: TextStyle(fontSize: 11, color: palette.muted)),
          ],
        ],
      ),
    );
  }
}
