import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../models/transfer.dart';
import '../services/result_view.dart';
import '../theme/app_palette.dart';
import 'buy_in_pill.dart';

/// A standings row: rank · avatar · name · signed net · net-bar; tap to expand
/// to who this player pays / receives from.
class StandingRow extends StatefulWidget {
  final int rank;
  final ResultCardData card;
  final CurrencySymbol symbol;
  final double maxAbsNet;
  final bool initiallyExpanded;

  const StandingRow({
    super.key,
    required this.rank,
    required this.card,
    required this.symbol,
    required this.maxAbsNet,
    this.initiallyExpanded = false,
  });

  @override
  State<StandingRow> createState() => _StandingRowState();
}

class _StandingRowState extends State<StandingRow> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final ResultCardData c = widget.card;
    final bool win = c.netMoney >= 0;
    final Color netColor = win ? palette.win : palette.loss;
    final double frac = widget.maxAbsNet <= 0
        ? 0
        : (c.netMoney.abs() / widget.maxAbsNet).clamp(0.0, 1.0);
    final String initial =
        c.name.isEmpty ? '?' : c.name.characters.first.toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InkWell(
          key: const Key('standingHeader'),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 18,
                  child: Text('${widget.rank}',
                      style: TextStyle(
                          fontFamily: 'DMMono', fontSize: 13, color: palette.muted)),
                ),
                CircleAvatar(
                  radius: 14,
                  backgroundColor: theme.colorScheme.primary,
                  child: Text(initial,
                      style: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'PlusJakartaSans',
                          fontWeight: FontWeight.w700,
                          fontSize: 12)),
                ),
                const SizedBox(width: 10),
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
                                          fontSize: 15)),
                                ),
                                const SizedBox(width: 6),
                                BuyInPill(count: c.buyInCount),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(formatSigned(c.netMoney, widget.symbol),
                              style: TextStyle(
                                  fontFamily: 'DMMono',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: netColor)),
                        ],
                      ),
                      const SizedBox(height: 5),
                      _NetBar(
                          frac: frac,
                          win: win,
                          color: netColor,
                          track: palette.surfaceAlt),
                    ],
                  ),
                ),
                Icon(_open ? Icons.expand_less : Icons.expand_more,
                    size: 18, color: palette.muted),
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.fromLTRB(50, 0, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final Transfer tx in c.receiving)
                  _DetailLine(
                      label: t.transferFrom(tx.from),
                      amount: formatMoney(tx.amount, widget.symbol),
                      color: palette.win),
                for (final Transfer tx in c.paying)
                  _DetailLine(
                      label: t.transferTo(tx.to),
                      amount: formatMoney(tx.amount, widget.symbol),
                      color: palette.loss),
              ],
            ),
          ),
      ],
    );
  }
}

class _NetBar extends StatelessWidget {
  final double frac;
  final bool win;
  final Color color;
  final Color track;
  const _NetBar(
      {required this.frac,
      required this.win,
      required this.color,
      required this.track});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 4,
      child: Stack(
        children: <Widget>[
          Container(
            decoration: BoxDecoration(
                color: track, borderRadius: BorderRadius.circular(3)),
          ),
          Align(
            alignment: win ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: frac == 0 ? 0.001 : frac,
              child: Container(
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(3)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  final String label;
  final String amount;
  final Color color;
  const _DetailLine(
      {required this.label, required this.amount, required this.color});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label, style: TextStyle(fontSize: 13, color: palette.muted)),
          Text(amount,
              style: TextStyle(
                  fontFamily: 'DMMono', fontSize: 13, color: color)),
        ],
      ),
    );
  }
}
