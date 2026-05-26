import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../services/result_view.dart';

/// Dark, export-only settlement card rendered off-screen and captured to a PNG
/// for sharing. Not used in the interactive tree.
class ResultShareCard extends StatelessWidget {
  final Room room;
  const ResultShareCard({super.key, required this.room});

  static const double cardWidth = 360;

  static const _bg = Color(0xFF0B0D10);
  static const _surface = Color(0xFF161A1F);
  static const _accent = Color(0xFFF59E0B);
  static const _fg = Color(0xFFE7EAEE);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final symbol = room.config.currencySymbol;
    final cards = buildResultCards(room);
    final adjustmentChips = room.settlement?.adjustmentChips;

    return Material(
      color: _bg,
      child: Container(
        width: cardWidth,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ColorUp',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w700, color: _accent)),
            const SizedBox(height: 8),
            Text(t.resultRoomLabel(room.code),
                style: const TextStyle(color: _fg, fontSize: 14)),
            const SizedBox(height: 2),
            Text(
              t.configSummary(
                  room.config.startingAmount, room.config.chipsPerUnit.round(), symbol.glyph),
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
            if (adjustmentChips != null) ...[
              const SizedBox(height: 4),
              Text(t.adjustmentNote(adjustmentChips),
                  style: const TextStyle(
                      fontStyle: FontStyle.italic,
                      color: Colors.white60,
                      fontSize: 11)),
            ],
            const SizedBox(height: 16),
            ...cards.map((c) => _cardBlock(t, c, symbol)),
            const SizedBox(height: 8),
            Text(t.shareCardFooter,
                style: const TextStyle(color: Colors.white38, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _cardBlock(AppLocalizations t, ResultCardData c, CurrencySymbol symbol) {
    final color = c.netMoney > 0
        ? Colors.greenAccent
        : c.netMoney < 0
            ? Colors.redAccent
            : Colors.white54;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(c.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _fg, fontSize: 16, fontWeight: FontWeight.w500)),
              ),
              const SizedBox(width: 8),
              Text(formatSigned(c.netMoney, symbol),
                  style: TextStyle(fontFamily: 'Menlo', color: color, fontSize: 14)),
            ],
          ),
          if (c.receiving.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(t.labelReceives,
                style: const TextStyle(
                    fontSize: 10, color: Colors.white54, letterSpacing: 1.2)),
            ...c.receiving.map((tx) => _line(tx.from, formatMoney(tx.amount, symbol))),
          ],
          if (c.paying.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(t.labelPays,
                style: const TextStyle(
                    fontSize: 10, color: Colors.white54, letterSpacing: 1.2)),
            ...c.paying.map((tx) => _line(tx.to, formatMoney(tx.amount, symbol))),
          ],
          if (c.netMoney == 0 && c.receiving.isEmpty && c.paying.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(t.labelEven, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: _fg, fontSize: 12)),
            Text(value, style: const TextStyle(fontFamily: 'Menlo', color: _fg, fontSize: 12)),
          ],
        ),
      );
}
