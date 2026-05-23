import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import '../format.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/result_view.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/player_card.dart';
import '../widgets/result_share_card.dart';

class HostResultScreen extends ConsumerWidget {
  const HostResultScreen({super.key});

  Future<void> _shareImage(BuildContext context, Room room) async {
    final messenger = ScaffoldMessenger.of(context);
    final t = AppLocalizations.of(context);
    try {
      final bytes = await ScreenshotController().captureFromWidget(
        ResultShareCard(room: room),
        context: context,
        pixelRatio: 3.0,
      );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/colorup-${room.code}.png');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: t.shareCardCaption(room.code),
      );
    } catch (e, st) {
      debugPrint('share result image failed: $e\n$st');
      messenger.showSnackBar(SnackBar(content: Text(t.shareFailed)));
    }
  }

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
    final cards = buildResultCards(room);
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
            FilledButton.icon(
              onPressed: () => _shareImage(context, room),
              icon: const Icon(Icons.ios_share),
              label: Text(t.buttonShareResult),
            ),
            const SizedBox(height: 8),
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
