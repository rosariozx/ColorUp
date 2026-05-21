import 'package:flutter/material.dart';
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
    final color = netMoney > 0 ? Colors.greenAccent : netMoney < 0 ? Colors.redAccent : Colors.white54;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(border: Border.all(color: Colors.white12), borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500))),
              Text(formatSigned(netMoney, symbol), style: TextStyle(fontFamily: 'Menlo', color: color)),
            ],
          ),
          if (receiving.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('RECEIVES', style: TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
            const SizedBox(height: 4),
            ...receiving.map((t) => _row(t.from, formatMoney(t.amount, symbol))),
          ],
          if (paying.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('PAYS', style: TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
            const SizedBox(height: 4),
            ...paying.map((t) => _row(t.to, formatMoney(t.amount, symbol))),
          ],
          if (netMoney == 0 && receiving.isEmpty && paying.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 8), child: Text('Even.', style: TextStyle(color: Colors.white54))),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [Expanded(child: Text(label)), Text(value, style: const TextStyle(fontFamily: 'Menlo'))]),
      );
}
