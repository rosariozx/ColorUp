import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../format.dart';
import '../models/room.dart';
import '../models/transfer.dart';
import '../providers/app_providers.dart';
import '../widgets/player_card.dart';

class HostResultScreen extends ConsumerWidget {
  const HostResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(currentRoomProvider);
    if (room == null || room.settlement == null) {
      return const Scaffold(body: Center(child: Text('No settlement yet.')));
    }

    final symbol = room.config.currencySymbol;
    final transfers = room.settlement!.transfers;
    final active = room.players.where((p) => p.submission != null && !p.submission!.markedAbsent).toList();
    final cards = active.map((p) {
      final chipsIn = p.submission!.buyInCount * room.config.startingAmount;
      final net = ((p.submission!.remainingChips - chipsIn) / room.config.chipsPerUnit * 100).round() / 100;
      return _CardData(
        name: p.name,
        netMoney: net,
        paying: transfers.where((t) => t.from == p.name).toList(),
        receiving: transfers.where((t) => t.to == p.name).toList(),
      );
    }).toList()
      ..sort((a, b) => b.netMoney.compareTo(a.netMoney));

    final textBuf = StringBuffer('ColorUp · room ${room.code}\n');
    if (room.settlement!.adjustmentChips != null) {
      textBuf.writeln('Settled with a ${room.settlement!.adjustmentChips}-chip recount adjustment');
    }
    textBuf.writeln();
    for (final c in cards) {
      textBuf.writeln('${c.name}: ${formatSigned(c.netMoney, symbol)}');
      for (final t in c.receiving) {
        textBuf.writeln('  receives ${formatMoney(t.amount, symbol)} from ${t.from}');
      }
      for (final t in c.paying) {
        textBuf.writeln('  pays ${formatMoney(t.amount, symbol)} to ${t.to}');
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settlement')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Room ${room.code}', style: const TextStyle(color: Colors.white54)),
            const SizedBox(height: 6),
            Text(
              '${room.config.startingAmount} chips per buy-in · ${room.config.chipsPerUnit} chips = 1${symbol.glyph}',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            if (room.settlement!.adjustmentChips != null) ...[
              const SizedBox(height: 4),
              Text(
                'Settled with a ${room.settlement!.adjustmentChips}-chip recount adjustment',
                style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.white60, fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            ...cards.map((c) => PlayerCard(
                  name: c.name,
                  netMoney: c.netMoney,
                  symbol: symbol,
                  paying: c.paying,
                  receiving: c.receiving,
                )),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: textBuf.toString())),
              child: const Text('Copy as text'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardData {
  final String name;
  final double netMoney;
  final List<Transfer> paying;
  final List<Transfer> receiving;
  _CardData({required this.name, required this.netMoney, required this.paying, required this.receiving});
}
