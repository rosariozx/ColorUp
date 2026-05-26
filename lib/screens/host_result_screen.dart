import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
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
    final overlay = Overlay.of(context);
    final boundaryKey = GlobalKey();

    // iOS requires a non-zero popover anchor rect for the share sheet (mandatory
    // on iPad, validated on iPhone). Capture the screen bounds now, before any
    // await, so we don't read a possibly-deactivated context later.
    final originBox = context.findRenderObject() as RenderBox?;
    final sharePositionOrigin = (originBox != null && originBox.hasSize)
        ? originBox.localToGlobal(Offset.zero) & originBox.size
        : const Rect.fromLTWH(0, 0, 1, 1);

    // Capture by mounting the card off-screen in the app's REAL overlay and
    // reading back its RepaintBoundary. We can't use screenshot's
    // captureFromWidget: it builds a second RenderView bound to the one live
    // FlutterView, which Flutter rejects with "invalid reuse after
    // initialization failure". Mounting in the overlay also means the card
    // inherits Localizations / Directionality / Theme from the live tree.
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: -10000,
        top: 0,
        child: RepaintBoundary(
          key: boundaryKey,
          child: ResultShareCard(room: room),
        ),
      ),
    );

    try {
      overlay.insert(entry);
      // Let the off-screen card build, lay out, and paint before capture.
      await Future.delayed(const Duration(milliseconds: 100));
      final boundary =
          boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = byteData!.buffer.asUint8List();

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/colorup-${room.code}.png');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: t.shareCardCaption(room.code),
        sharePositionOrigin: sharePositionOrigin,
      );
    } catch (e, st) {
      debugPrint('share result image failed: $e\n$st');
      messenger.showSnackBar(SnackBar(content: Text('${t.shareFailed}\n$e')));
    } finally {
      entry.remove();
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
              t.configSummary(room.config.startingAmount, room.config.chipsPerUnit.round(), symbol.glyph),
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
