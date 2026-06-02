import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../format.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../providers/currency_provider.dart';
import '../services/result_view.dart';
import '../widgets/currency_picker_button.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';
import '../widgets/result_body.dart';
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
      messenger.showSnackBar(
        SnackBar(
          content: Text(t.shareFailed),
          action: SnackBarAction(
            label: t.buttonCopyAsText,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _resultText(t, room)));
            },
          ),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      entry.remove();
    }
  }

  String _resultText(AppLocalizations t, Room room) {
    final symbol = room.config.currencySymbol;
    final cards = buildResultCards(room);
    final adj = room.settlement?.adjustmentChips;
    final buf = StringBuffer('${t.clipboardHeader(room.code)}\n');
    if (adj != null) buf.writeln(t.adjustmentNote(adj));
    buf.writeln();
    for (final c in cards) {
      buf.writeln('${c.name}: ${formatSigned(c.netMoney, symbol)}');
      for (final tx in c.receiving) {
        buf.writeln(t.clipboardReceivesLine(formatMoney(tx.amount, symbol), tx.from));
      }
      for (final tx in c.paying) {
        buf.writeln(t.clipboardPaysLine(formatMoney(tx.amount, symbol), tx.to));
      }
    }
    return buf.toString();
  }

  void _openShareSheet(BuildContext context, WidgetRef ref, Room room) {
    final AppLocalizations t = AppLocalizations.of(context);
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
                _shareImage(context, room);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy_outlined),
              title: Text(t.buttonCopyAsText),
              onTap: () {
                Clipboard.setData(ClipboardData(text: _resultText(t, room)));
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onCurrencyPicked(WidgetRef ref, CurrencySymbol? choice) async {
    await ref.read(currencyPreferenceProvider.notifier).set(choice);
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    final CurrencySymbol effective = ref.read(effectiveCurrencyProvider);
    await ref.read(roomRepositoryProvider)
        .updateRoomCurrency(code: code, symbol: effective);
    ref.read(hostSessionProvider.notifier).bump();
  }

  void _done(BuildContext context, WidgetRef ref) {
    ref.read(hostSessionProvider.notifier).clear();
    context.go('/');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations t = AppLocalizations.of(context);
    final session = ref.watch(hostSessionProvider);
    final String? code = session.code;
    final Room? room = code == null ? null : ref.read(roomRepositoryProvider).snapshot(code);
    if (room == null || room.settlement == null) {
      return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t.resultAppBar),
        automaticallyImplyLeading: false,
        actions: <Widget>[
          CurrencyPickerButton(onPicked: (c) => _onCurrencyPicked(ref, c)),
          const LanguagePickerButton(),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ResultBody(room: room),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: <Widget>[
                    PrimaryButton(
                      label: t.buttonShareResult,
                      onPressed: () => _openShareSheet(context, ref, room),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: () => _done(context, ref),
                        child: Text(t.buttonDone),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
