import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../models/transfer.dart';
import '../services/result_view.dart';
import '../theme/app_palette.dart';
import 'buy_in_pill.dart';
import 'chip_mark.dart';

/// Export-only settlement card rendered off-screen and captured to a PNG for
/// sharing. Clean Slate, follows the host's current theme (light/dark), and
/// packs the full result so the chat has everything needed to act on:
/// header (room/date/config) · winner banner · superlatives · Pot/Players/
/// Transfers stats · full standings with signed net + net-bar · settle-up
/// transfer list · override note · footer.
class ResultShareCard extends StatelessWidget {
  final Room room;
  const ResultShareCard({super.key, required this.room});

  static const double cardWidth = 380;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final CurrencySymbol symbol = room.config.currencySymbol;
    final List<ResultCardData> cards = buildResultCards(room);
    final ResultSummary summary = resultSummary(room);
    final List<Transfer> transfers =
        room.settlement?.transfers ?? const <Transfer>[];
    final int? adj = room.settlement?.adjustmentChips;
    final double maxAbs = cards.fold<double>(
        0, (m, c) => c.netMoney.abs() > m ? c.netMoney.abs() : m);

    String two(int n) => n.toString().padLeft(2, '0');
    final DateTime created = room.createdAt.toLocal();
    final String dateLabel =
        '${two(created.month)}/${two(created.day)} ${two(created.hour)}:${two(created.minute)}';
    final String configLabel = t.configPillLabel(
      room.config.startingAmount,
      '${symbol.glyph}${(room.config.startingAmount / room.config.chipsPerUnit).toStringAsFixed(0)}',
    );

    Widget sectionLabel(String s) => Text(
          s.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10.5,
            letterSpacing: 0.9,
            fontWeight: FontWeight.w700,
            color: palette.muted,
          ),
        );

    Widget stat(String label, String value, String sub) => Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          decoration: BoxDecoration(
            border: Border.all(color: palette.border),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(label.toUpperCase(),
                  style: TextStyle(
                      fontSize: 9.5,
                      letterSpacing: 0.8,
                      color: palette.muted,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(value,
                  style: const TextStyle(
                      fontFamily: 'DMMono',
                      fontWeight: FontWeight.w700,
                      fontSize: 17)),
              if (sub.isNotEmpty) ...<Widget>[
                const SizedBox(height: 1),
                Text(sub, style: TextStyle(fontSize: 10, color: palette.muted)),
              ],
            ],
          ),
        );

    Widget superlative(Widget leading, String label, String value) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            border: Border.all(color: palette.border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: <Widget>[
              leading,
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(label,
                        style:
                            TextStyle(fontSize: 9.5, color: palette.muted)),
                    Text(value,
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        );

    Widget standingRow(int rank, ResultCardData c) {
      final bool win = c.netMoney >= 0;
      final Color netColor = win ? palette.win : palette.loss;
      final String initial =
          c.name.isEmpty ? '?' : c.name.characters.first.toUpperCase();
      final double frac =
          maxAbs <= 0 ? 0 : (c.netMoney.abs() / maxAbs).clamp(0.0, 1.0);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 15,
              child: Text('$rank',
                  style: TextStyle(
                      fontFamily: 'DMMono',
                      fontSize: 11.5,
                      color: palette.muted)),
            ),
            CircleAvatar(
              radius: 12,
              backgroundColor: theme.colorScheme.primary,
              child: Text(initial,
                  style: TextStyle(
                      color: theme.colorScheme.onPrimary,
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 10)),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      // Name gets all the slack before the pill; only the
                      // name ellipsizes, the pill and net never clip.
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(c.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5)),
                            ),
                            const SizedBox(width: 6),
                            BuyInPill(count: c.buyInCount, fontSize: 10),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(formatSigned(c.netMoney, symbol),
                          style: TextStyle(
                              fontFamily: 'DMMono',
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: netColor)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 3,
                    child: Stack(
                      children: <Widget>[
                        Container(
                          decoration: BoxDecoration(
                            color: palette.surfaceAlt,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        if (frac > 0)
                          Align(
                            alignment: win
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            child: FractionallySizedBox(
                              widthFactor: frac,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: netColor,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget transferRow(Transfer tx) {
      final String initial =
          tx.from.isEmpty ? '?' : tx.from.characters.first.toUpperCase();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            CircleAvatar(
              radius: 10,
              backgroundColor: palette.surfaceAlt,
              child: Text(initial,
                  style: TextStyle(
                      color: palette.muted,
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 9)),
            ),
            const SizedBox(width: 8),
            Text(tx.from,
                style: const TextStyle(
                    fontWeight: FontWeight.w500, fontSize: 13)),
            const SizedBox(width: 6),
            Icon(Icons.arrow_forward, size: 14, color: palette.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(tx.to,
                  style: const TextStyle(
                      fontWeight: FontWeight.w500, fontSize: 13)),
            ),
            Text(formatMoney(tx.amount, symbol),
                style: const TextStyle(
                    fontFamily: 'DMMono',
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5)),
          ],
        ),
      );
    }

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: Container(
        width: cardWidth,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Header band
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                children: <Widget>[
                  ChipMark(
                    size: 36,
                    rimColor: theme.colorScheme.primary,
                    rimAltColor: Color.lerp(theme.colorScheme.primary,
                        theme.scaffoldBackgroundColor, 0.55)!,
                    faceColor: theme.colorScheme.primary,
                    cutColor: palette.surfaceAlt,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'ColorUp',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${t.resultRoomLabel(room.code)} · $dateLabel',
                          style:
                              TextStyle(fontSize: 11.5, color: palette.muted),
                        ),
                        Text(
                          configLabel,
                          style:
                              TextStyle(fontSize: 11, color: palette.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Body
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (summary.allSquare) ...<Widget>[
                    Text(
                      t.headerAllSquare,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.allSquareSubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                  ] else ...<Widget>[
                    // Winner banner
                    if (summary.winner != null) ...<Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[
                              theme.colorScheme.primary,
                              Color.lerp(theme.colorScheme.primary,
                                  theme.colorScheme.surface, 0.25)!,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: <Widget>[
                            const Text('🏆',
                                style: TextStyle(fontSize: 20)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(t.labelBiggestWinner,
                                      style: TextStyle(
                                          color: theme.colorScheme.onPrimary
                                              .withValues(alpha: 0.80),
                                          fontSize: 10.5)),
                                  Text(summary.winner!.name,
                                      style: TextStyle(
                                          color: theme.colorScheme.onPrimary,
                                          fontFamily: 'PlusJakartaSans',
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16)),
                                ],
                              ),
                            ),
                            Text(formatSigned(summary.winner!.netMoney, symbol),
                                style: TextStyle(
                                    color: theme.colorScheme.onPrimary,
                                    fontFamily: 'DMMono',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    // Superlatives
                    Row(
                      children: <Widget>[
                        if (summary.biggestLoss != null)
                          Expanded(
                            child: superlative(
                              const Text('💸', style: TextStyle(fontSize: 14)),
                              t.labelRoughNight,
                              '${summary.biggestLoss!.name} ${formatSigned(summary.biggestLoss!.netMoney, symbol)}',
                            ),
                          ),
                        if (summary.biggestLoss != null &&
                            summary.mostBuyInsName != null)
                          const SizedBox(width: 7),
                        if (summary.mostBuyInsName != null)
                          Expanded(
                            child: superlative(
                              ChipMark(
                                size: 14,
                                rimColor: theme.colorScheme.primary,
                                rimAltColor: Color.lerp(theme.colorScheme.primary,
                                    theme.scaffoldBackgroundColor, 0.55)!,
                                faceColor: theme.colorScheme.primary,
                                cutColor: palette.surfaceAlt,
                              ),
                              t.labelMostBuyIns,
                              '${summary.mostBuyInsName} ×${summary.mostBuyIns}',
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Stats row
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(
                              child: stat(
                                  t.statPot,
                                  '${summary.potChips}',
                                  formatMoney(summary.potMoney, symbol))),
                          const SizedBox(width: 7),
                          Expanded(
                              child: stat(
                                  t.statPlayers,
                                  '${summary.playerCount}',
                                  '')),
                          const SizedBox(width: 7),
                          Expanded(
                              child: stat(
                                  t.statTransfers,
                                  '${summary.transferCount}',
                                  '')),
                        ],
                      ),
                    ),
                  ],
                  if (cards.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        sectionLabel(t.sectionStandings),
                        const Spacer(),
                        const BuyInsLegend(fontSize: 10),
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (int i = 0; i < cards.length; i++)
                      standingRow(i + 1, cards[i]),
                  ],
                  if (transfers.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    sectionLabel(t.sectionSettleUp),
                    const SizedBox(height: 4),
                    for (final Transfer tx in transfers) transferRow(tx),
                  ],
                  if (adj != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      t.adjustmentNote(adj),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontStyle: FontStyle.italic,
                          color: palette.muted,
                          fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
            // Footer
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: palette.border)),
              ),
              child: Center(
                child: Text(
                  t.shareCardFooter,
                  style: TextStyle(color: palette.muted, fontSize: 11.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
