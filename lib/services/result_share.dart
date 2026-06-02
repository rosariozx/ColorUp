import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../format.dart';
import '../models/room.dart';
import '../services/result_view.dart';
import '../widgets/result_share_card.dart';

Future<void> shareResultImage(BuildContext context, Room room) async {
  final messenger = ScaffoldMessenger.of(context);
  final t = AppLocalizations.of(context);
  final overlay = Overlay.of(context);
  final boundaryKey = GlobalKey();
  final originBox = context.findRenderObject() as RenderBox?;
  final sharePositionOrigin = (originBox != null && originBox.hasSize)
      ? originBox.localToGlobal(Offset.zero) & originBox.size
      : const Rect.fromLTWH(0, 0, 1, 1);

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
      <XFile>[XFile(file.path)],
      text: t.shareCardCaption(room.code),
      sharePositionOrigin: sharePositionOrigin,
    );
  } catch (e, st) {
    debugPrint('share result image failed: $e\n$st');
    messenger.showSnackBar(
      SnackBar(
        content: Text(t.shareFailed),
        action: SnackBarAction(
          label: t.buttonCopyAsText,
          onPressed: () {
            Clipboard.setData(ClipboardData(text: resultText(t, room)));
          },
        ),
        duration: const Duration(seconds: 6),
      ),
    );
  } finally {
    entry.remove();
  }
}

String resultText(AppLocalizations t, Room room) {
  final symbol = room.config.currencySymbol;
  final cards = buildResultCards(room);
  final adj = room.settlement?.adjustmentChips;
  final buf = StringBuffer('${t.clipboardHeader(room.code)}\n');
  if (adj != null) buf.writeln(t.adjustmentNote(adj));
  buf.writeln();
  for (final c in cards) {
    buf.writeln('${c.name}: ${formatSigned(c.netMoney, symbol)}');
    for (final tx in c.receiving) {
      buf.writeln(
          t.clipboardReceivesLine(formatMoney(tx.amount, symbol), tx.from));
    }
    for (final tx in c.paying) {
      buf.writeln(t.clipboardPaysLine(formatMoney(tx.amount, symbol), tx.to));
    }
  }
  return buf.toString();
}

void openShareSheet(BuildContext context, Room room) {
  final t = AppLocalizations.of(context);
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: Text(t.buttonShareResult),
            onTap: () {
              Navigator.of(ctx).pop();
              shareResultImage(context, room);
            },
          ),
          ListTile(
            leading: const Icon(Icons.copy_outlined),
            title: Text(t.buttonCopyAsText),
            onTap: () {
              Clipboard.setData(ClipboardData(text: resultText(t, room)));
              Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    ),
  );
}
