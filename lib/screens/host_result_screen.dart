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
import '../theme/app_palette.dart';
import '../widgets/app_card.dart';
import '../widgets/currency_picker_button.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';
import '../widgets/result_share_card.dart';
import '../widgets/standing_row.dart';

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
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final session = ref.watch(hostSessionProvider);
    final String? code = session.code;
    final Room? room = code == null ? null : ref.read(roomRepositoryProvider).snapshot(code);
    if (room == null || room.settlement == null) {
      return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));
    }

    final symbol = room.config.currencySymbol;
    final cards = buildResultCards(room);
    final summary = resultSummary(room);
    final transfers = room.settlement!.transfers;
    final double maxAbs = cards.fold<double>(
        0, (m, c) => c.netMoney.abs() > m ? c.netMoney.abs() : m);
    final String dateLabel = _formatDate(room.createdAt);
    final String configLabel =
        t.configPillLabel(room.config.startingAmount, '${symbol.glyph}${(room.config.startingAmount / room.config.chipsPerUnit).toStringAsFixed(0)}');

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
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            // ✓ header
            Center(
              child: Column(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: palette.win, shape: BoxShape.circle),
                    child: const Icon(Icons.check, color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(t.headerAllSettled,
                      style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 2),
                  Text('${t.resultRoomLabel(room.code)} · $dateLabel · $configLabel',
                      style: TextStyle(fontSize: 12.5, color: palette.muted)),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (summary.allSquare) ...<Widget>[
              AppCard(
                child: Column(
                  children: <Widget>[
                    Text(t.headerAllSquare, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(t.allSquareSubtitle,
                        style: TextStyle(color: palette.muted), textAlign: TextAlign.center),
                  ],
                ),
              ),
            ] else ...<Widget>[
              // 🏆 winner banner
              if (summary.winner != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: <Color>[theme.colorScheme.primary,
                            Color.lerp(theme.colorScheme.primary, Colors.white, 0.25)!]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Text('🏆', style: TextStyle(fontSize: 22)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(t.labelBiggestWinner,
                                style: const TextStyle(color: Colors.white70, fontSize: 11)),
                            Text(summary.winner!.name,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontFamily: 'PlusJakartaSans',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17)),
                          ],
                        ),
                      ),
                      Text(formatSigned(summary.winner!.netMoney, symbol),
                          style: const TextStyle(
                              color: Colors.white,
                              fontFamily: 'DMMono',
                              fontWeight: FontWeight.w700,
                              fontSize: 17)),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              // superlatives
              Row(
                children: <Widget>[
                  if (summary.biggestLoss != null)
                    Expanded(
                      child: _Superlative(
                        emoji: '💸',
                        label: t.labelRoughNight,
                        value: '${summary.biggestLoss!.name} ${formatSigned(summary.biggestLoss!.netMoney, symbol)}',
                      ),
                    ),
                  if (summary.biggestLoss != null && summary.mostBuyInsName != null)
                    const SizedBox(width: 8),
                  if (summary.mostBuyInsName != null)
                    Expanded(
                      child: _Superlative(
                        emoji: '🪙',
                        label: t.labelMostBuyIns,
                        value: '${summary.mostBuyInsName} ×${summary.mostBuyIns}',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              // stats row — IntrinsicHeight so all three boxes match the tallest;
              // each _Stat centers its content vertically so columns with no sub
              // (e.g. Players) don't look empty at the bottom.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: _Stat(label: t.statPot, value: '${summary.potChips}', sub: formatMoney(summary.potMoney, symbol))),
                    const SizedBox(width: 8),
                    Expanded(child: _Stat(label: t.statPlayers, value: '${summary.playerCount}', sub: '')),
                    const SizedBox(width: 8),
                    Expanded(child: _Stat(label: t.statTransfers, value: '${summary.transferCount}', sub: t.statMin)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // standings
              Text(t.sectionStandings, style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < cards.length; i++) ...<Widget>[
                      if (i > 0) Divider(height: 1, color: palette.border),
                      StandingRow(
                        rank: i + 1,
                        card: cards[i],
                        symbol: symbol,
                        maxAbsNet: maxAbs,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // settle up
              Text(t.sectionSettleUp, style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < transfers.length; i++) ...<Widget>[
                      if (i > 0) Divider(height: 1, color: palette.border),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text('${transfers[i].from} → ${transfers[i].to}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500, fontSize: 15)),
                            ),
                            Text(formatMoney(transfers[i].amount, symbol),
                                style: const TextStyle(
                                    fontFamily: 'DMMono',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (room.settlement!.adjustmentChips != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(t.adjustmentNote(room.settlement!.adjustmentChips!),
                    style: TextStyle(
                        fontStyle: FontStyle.italic, fontSize: 13, color: palette.muted),
                    textAlign: TextAlign.center),
              ],
            ],
            const SizedBox(height: 20),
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
    );
  }

  static String _formatDate(DateTime d) {
    final String mm = d.month.toString().padLeft(2, '0');
    final String dd = d.day.toString().padLeft(2, '0');
    final String hh = d.hour.toString().padLeft(2, '0');
    final String min = d.minute.toString().padLeft(2, '0');
    return '$mm/$dd $hh:$min';
  }
}

class _Superlative extends StatelessWidget {
  final String emoji;
  final String label;
  final String value;
  const _Superlative({required this.emoji, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: <Widget>[
          Text(emoji),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: TextStyle(fontSize: 10.5, color: palette.muted)),
                Text(value,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  const _Stat({required this.label, required this.value, required this.sub});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    // The parent Row wraps us in IntrinsicHeight so every box matches the
    // tallest; centering the column keeps a stat with no `sub` (Players)
    // visually balanced in the middle of its box.
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(label.toUpperCase(),
              style: TextStyle(
                  fontSize: 10.5, letterSpacing: 0.9, color: palette.muted)),
          const SizedBox(height: 3),
          Text(value,
              style: const TextStyle(
                  fontFamily: 'DMMono', fontWeight: FontWeight.w700, fontSize: 19)),
          if (sub.isNotEmpty) ...<Widget>[
            const SizedBox(height: 1),
            Text(sub, style: TextStyle(fontSize: 11, color: palette.muted)),
          ],
        ],
      ),
    );
  }
}
