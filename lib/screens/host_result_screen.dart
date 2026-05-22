import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../format.dart';
import '../models/room.dart';
import '../models/transfer.dart';
import '../providers/app_providers.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/player_card.dart';

class HostResultScreen extends ConsumerWidget {
  const HostResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final session = ref.watch(hostSessionProvider);
    final code = session.code;
    final room = code == null ? null : ref.read(roomRepositoryProvider).snapshot(code);
    if (room == null || room.settlement == null) {
      return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));
    }

    final symbol = room.config.currencySymbol;
    final transfers = room.settlement!.transfers;
    final active = room.players
        .where((p) => p.submission != null && !p.submission!.markedAbsent)
        .toList();
    final cards = active.map((p) {
      final chipsIn = p.submission!.buyInCount * room.config.startingAmount;
      final net = ((p.submission!.remainingChips - chipsIn) / room.config.chipsPerUnit * 100).round() / 100;
      return _CardData(
        name: p.name,
        netMoney: net,
        paying: transfers.where((tx) => tx.from == p.name).toList(),
        receiving: transfers.where((tx) => tx.to == p.name).toList(),
      );
    }).toList()
      ..sort((a, b) => b.netMoney.compareTo(a.netMoney));

    final adjustmentChips = room.settlement!.adjustmentChips;

    final textBuf = StringBuffer('${t.clipboardHeader(room.code)}\n');
    if (adjustmentChips != null) {
      textBuf.writeln(t.adjustmentNote(adjustmentChips));
    }
    textBuf.writeln();
    for (final c in cards) {
      textBuf.writeln('${c.name}: ${formatSigned(c.netMoney, symbol)}');
      for (final tx in c.receiving) {
        textBuf.writeln(t.clipboardReceivesLine(formatMoney(tx.amount, symbol), tx.from));
      }
      for (final tx in c.paying) {
        textBuf.writeln(t.clipboardPaysLine(formatMoney(tx.amount, symbol), tx.to));
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t.resultAppBar),
        actions: const [LanguagePickerButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(t.resultRoomLabel(room.code), style: const TextStyle(color: Colors.white54)),
            const SizedBox(height: 6),
            Text(
              t.configSummary(room.config.startingAmount, room.config.chipsPerUnit, symbol.glyph),
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            if (adjustmentChips != null) ...[
              const SizedBox(height: 4),
              Text(
                t.adjustmentNote(adjustmentChips),
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Colors.white60,
                  fontSize: 12,
                ),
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
              child: Text(t.buttonCopyAsText),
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
  _CardData({
    required this.name,
    required this.netMoney,
    required this.paying,
    required this.receiving,
  });
}
