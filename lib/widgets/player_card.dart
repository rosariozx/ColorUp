import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../models/transfer.dart';

class PlayerCard extends StatelessWidget {
  final String name;
  final double netMoney;
  final CurrencySymbol symbol;
  final List<Transfer> paying;
  final List<Transfer> receiving;

  const PlayerCard({
    super.key,
    required this.name,
    required this.netMoney,
    required this.symbol,
    required this.paying,
    required this.receiving,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final color = netMoney > 0
        ? Colors.greenAccent
        : netMoney < 0
            ? Colors.redAccent
            : Colors.white54;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              ),
              Text(formatSigned(netMoney, symbol),
                  style: TextStyle(fontFamily: 'Menlo', color: color)),
            ],
          ),
          if (receiving.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(t.labelReceives,
                style: const TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
            const SizedBox(height: 4),
            ...receiving.map((tx) => _row(tx.from, formatMoney(tx.amount, symbol))),
          ],
          if (paying.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(t.labelPays,
                style: const TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
            const SizedBox(height: 4),
            ...paying.map((tx) => _row(tx.to, formatMoney(tx.amount, symbol))),
          ],
          if (netMoney == 0 && receiving.isEmpty && paying.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(t.labelEven, style: const TextStyle(color: Colors.white54)),
            ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontFamily: 'Menlo')),
        ]),
      );
}
