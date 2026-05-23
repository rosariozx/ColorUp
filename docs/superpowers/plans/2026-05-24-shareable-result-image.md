# Shareable Settlement Image Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the host export the whole-table settlement as a dark PNG card and save/share it via the native share sheet, so players who left the WiFi can still receive their result (e.g. in WeChat).

**Architecture:** A pure helper `buildResultCards(Room)` produces the per-player view data consumed by both the on-screen result list and a new off-screen `ResultShareCard` widget. The host result screen renders that card to a PNG with the `screenshot` package (`captureFromWidget`, 3× pixel ratio), writes it to a temp file, and hands it to `share_plus`'s share sheet (which provides Save Image + WeChat/Messages/etc.).

**Tech Stack:** Flutter 3.44, Dart 3.12, `screenshot`, `share_plus`, `path_provider`. Existing: `flutter_localizations`/ARB i18n, Riverpod.

**Working Directory:** `/Users/williamchen/Documents/GitHub/ColorUp/`. Branch `main`. The v2.1 work is committed; 33 tests pass; `flutter analyze` is 0/0.

**Spec:** `docs/superpowers/specs/2026-05-23-shareable-result-image-design.md`.

---

## File Structure (delta)

```
lib/
├── services/
│   └── result_view.dart            # NEW: ResultCardData + buildResultCards(Room) (pure)
├── widgets/
│   └── result_share_card.dart      # NEW: dark export-only card widget
├── screens/
│   └── host_result_screen.dart     # MODIFY: adopt buildResultCards; add Share button + _shareImage
└── l10n/
    ├── app_en.arb                  # MODIFY: 4 new keys
    └── app_zh.arb                  # MODIFY: 4 new keys
ios/Runner/Info.plist               # MODIFY: NSPhotoLibraryAddUsageDescription
pubspec.yaml                        # MODIFY: screenshot, share_plus, path_provider
test/
├── result_view_test.dart           # NEW: pure unit tests
└── result_share_card_test.dart     # NEW: widget test
```

**Responsibility rules:**
- `result_view.dart` is pure (no Flutter widget imports) — net math + transfer partition + sort live here, once.
- `result_share_card.dart` is presentation only; it derives its data via `buildResultCards`.
- The host result screen owns the share orchestration (capture → temp file → share sheet).

---

## Task 1: Add dependencies and iOS photo-library permission

**Files:**
- Modify: `pubspec.yaml`
- Modify: `ios/Runner/Info.plist`

- [ ] **Step 1: Add the three dependencies to `pubspec.yaml`**

In the `dependencies:` block, after the `wakelock_plus:` line, add:

```yaml
  screenshot: ^3.0.0
  share_plus: ^10.1.4
  path_provider: ^2.1.5
```

- [ ] **Step 2: Resolve**

Run: `flutter pub get`
Expected: dependencies resolve. If `pub` selects different patch versions under the caret ranges, accept them. If resolution fails outright (hard version conflict with an existing package), report BLOCKED with the resolver output.

- [ ] **Step 3: Add the iOS usage-description key to `ios/Runner/Info.plist`**

Inside the top-level `<dict>` (next to the existing `NSLocalNetworkUsageDescription` key), add:

```xml
<key>NSPhotoLibraryAddUsageDescription</key>
<string>ColorUp saves the settlement image to your photo library when you choose Save Image.</string>
```

This is mandatory: iOS terminates the app the instant a user taps "Save Image" from the share sheet without this key present.

- [ ] **Step 4: Verify analyze + existing tests**

Run: `flutter analyze`
Expected: 0 issues.

Run: `flutter test`
Expected: 33 tests pass (no behavior change yet).

- [ ] **Step 5: Commit**

```bash
git add pubspec.yaml pubspec.lock ios/Runner/Info.plist
git commit -m "chore: add screenshot + share_plus + path_provider, iOS photo-add permission"
```

---

## Task 2: ARB keys for the share card and button

**Files:**
- Modify: `lib/l10n/app_en.arb`
- Modify: `lib/l10n/app_zh.arb`

- [ ] **Step 1: Add keys to `lib/l10n/app_en.arb`**

Find the line:

```json
  "buttonCopyAsText": "Copy as text",
```

Insert immediately after it:

```json
  "buttonShareResult": "Share result",
  "shareCardFooter": "Settled with ColorUp",
  "shareCardCaption": "ColorUp settlement · room {code}",
  "@shareCardCaption": {
    "placeholders": {
      "code": {"type": "String"}
    }
  },
  "shareFailed": "Couldn't create the image. Try again.",
```

- [ ] **Step 2: Add keys to `lib/l10n/app_zh.arb`**

Find the line:

```json
  "buttonCopyAsText": "复制为文本",
```

Insert immediately after it:

```json
  "buttonShareResult": "分享结果",
  "shareCardFooter": "由 ColorUp 结算",
  "shareCardCaption": "ColorUp 结算 · 房间 {code}",
  "shareFailed": "无法生成图片,请重试。",
```

(The `@shareCardCaption` metadata block lives only in the template `app_en.arb`; translation ARBs don't repeat placeholder metadata.)

- [ ] **Step 3: Regenerate localizations**

Run: `flutter pub get`
Expected: `lib/l10n/app_localizations*.dart` regenerate with `buttonShareResult`, `shareCardFooter`, `shareCardCaption(String code)`, `shareFailed` getters.

- [ ] **Step 4: Verify analyze + tests**

Run: `flutter analyze`
Expected: 0 issues.

Run: `flutter test`
Expected: 33 tests pass.

- [ ] **Step 5: Commit**

```bash
git add lib/l10n/
git commit -m "feat: ARB keys for share-result button and image card (en + zh)"
```

---

## Task 3: Extract `buildResultCards` pure helper (TDD) and adopt it in the result screen

**Files:**
- Create: `lib/services/result_view.dart`
- Create: `test/result_view_test.dart`
- Modify: `lib/screens/host_result_screen.dart`

- [ ] **Step 1: Write the failing test**

Create `test/result_view_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/result_view.dart';

Room makeSettledRoom() {
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  final room = Room(
    code: '1234',
    createdAt: epoch,
    status: RoomStatus.settled,
    config: const RoomConfig(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    ),
    players: [
      Player(
        name: 'A',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 1500, submittedAt: epoch),
      ),
      Player(
        name: 'B',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 500, submittedAt: epoch),
      ),
      Player(
        name: 'C',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 0,
            remainingChips: 0,
            submittedAt: epoch,
            markedAbsent: true),
      ),
      Player(name: 'D', joinedAt: epoch), // no submission
    ],
  );
  room.settlement = const Settlement(
    transfers: [Transfer(from: 'B', to: 'A', amount: 10.0)],
  );
  return room;
}

void main() {
  group('buildResultCards', () {
    test('excludes absent and not-submitted players', () {
      final cards = buildResultCards(makeSettledRoom());
      expect(cards.map((c) => c.name), ['A', 'B']);
    });

    test('computes net money rounded to 2 decimals', () {
      final cards = buildResultCards(makeSettledRoom());
      expect(cards[0].netMoney, 10.0); // (1500-1000)/50
      expect(cards[1].netMoney, -10.0); // (500-1000)/50
    });

    test('sorts by net descending', () {
      final cards = buildResultCards(makeSettledRoom());
      expect(cards.first.name, 'A');
      expect(cards.last.name, 'B');
    });

    test('partitions transfers into paying and receiving', () {
      final cards = buildResultCards(makeSettledRoom());
      final a = cards.firstWhere((c) => c.name == 'A');
      final b = cards.firstWhere((c) => c.name == 'B');
      expect(a.receiving, [const Transfer(from: 'B', to: 'A', amount: 10.0)]);
      expect(a.paying, isEmpty);
      expect(b.paying, [const Transfer(from: 'B', to: 'A', amount: 10.0)]);
      expect(b.receiving, isEmpty);
    });
  });
}
```

- [ ] **Step 2: Run the test — it fails to compile**

Run: `flutter test test/result_view_test.dart`
Expected: compile error — `result_view.dart` / `buildResultCards` undefined.

- [ ] **Step 3: Implement `lib/services/result_view.dart`**

```dart
import '../models/room.dart';
import '../models/transfer.dart';

/// Per-player view data for the settlement result, derived once and shared by
/// the on-screen result list and the shareable image card.
class ResultCardData {
  final String name;
  final double netMoney;
  final List<Transfer> paying;
  final List<Transfer> receiving;

  const ResultCardData({
    required this.name,
    required this.netMoney,
    required this.paying,
    required this.receiving,
  });
}

/// Builds the per-player result rows for a settled [room]: filters to active
/// submitters, computes each net (in money units, rounded to 2 decimals),
/// partitions the settlement transfers into amounts paid vs received, and
/// sorts by net descending. Returns an empty list if there is no settlement.
List<ResultCardData> buildResultCards(Room room) {
  final transfers = room.settlement?.transfers ?? const <Transfer>[];
  final active = room.players
      .where((p) => p.submission != null && !p.submission!.markedAbsent)
      .toList();
  final cards = active.map((p) {
    final chipsIn = p.submission!.buyInCount * room.config.startingAmount;
    final net =
        ((p.submission!.remainingChips - chipsIn) / room.config.chipsPerUnit * 100)
                .round() /
            100;
    return ResultCardData(
      name: p.name,
      netMoney: net,
      paying: transfers.where((tx) => tx.from == p.name).toList(),
      receiving: transfers.where((tx) => tx.to == p.name).toList(),
    );
  }).toList()
    ..sort((a, b) => b.netMoney.compareTo(a.netMoney));
  return cards;
}
```

- [ ] **Step 4: Run the test — it passes**

Run: `flutter test test/result_view_test.dart`
Expected: 4 tests pass.

- [ ] **Step 5: Adopt the helper in `lib/screens/host_result_screen.dart`**

Replace the entire file with:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../format.dart';
import '../providers/app_providers.dart';
import '../services/result_view.dart';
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
```

This removes the private `_CardData` class (now `ResultCardData` from the helper) and the inline card computation, and drops the now-unused `../models/room.dart` and `../models/transfer.dart` imports. `PlayerCard` still accepts `paying`/`receiving` as `List<Transfer>` — `ResultCardData`'s fields are exactly that type, so the call site is unchanged.

- [ ] **Step 6: Verify analyze + full suite**

Run: `flutter analyze`
Expected: 0 issues (no unused-import warnings).

Run: `flutter test`
Expected: 37 tests pass (33 + 4 new).

- [ ] **Step 7: Commit**

```bash
git add lib/services/result_view.dart test/result_view_test.dart lib/screens/host_result_screen.dart
git commit -m "refactor: extract buildResultCards; result screen consumes shared helper"
```

---

## Task 4: `ResultShareCard` widget

**Files:**
- Create: `lib/widgets/result_share_card.dart`
- Create: `test/result_share_card_test.dart`

- [ ] **Step 1: Write the failing widget test**

Create `test/result_share_card_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/widgets/result_share_card.dart';

Room makeSettledRoom() {
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  final room = Room(
    code: '1234',
    createdAt: epoch,
    status: RoomStatus.settled,
    config: const RoomConfig(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    ),
    players: [
      Player(
        name: 'Alice',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 1500, submittedAt: epoch),
      ),
      Player(
        name: 'Bob',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 500, submittedAt: epoch),
      ),
    ],
  );
  room.settlement = const Settlement(
    transfers: [Transfer(from: 'Bob', to: 'Alice', amount: 10.0)],
  );
  return room;
}

void main() {
  testWidgets('renders player names, nets, and a transfer', (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ResultShareCard(room: makeSettledRoom())),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('+\$10.00'), findsOneWidget); // Alice net
    expect(find.text('-\$10.00'), findsOneWidget); // Bob net
    expect(find.text('Settled with ColorUp'), findsOneWidget); // footer
  });
}
```

- [ ] **Step 2: Run the test — it fails to compile**

Run: `flutter test test/result_share_card_test.dart`
Expected: compile error — `result_share_card.dart` / `ResultShareCard` undefined.

- [ ] **Step 3: Implement `lib/widgets/result_share_card.dart`**

```dart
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
                  room.config.startingAmount, room.config.chipsPerUnit, symbol.glyph),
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
              Text(c.name,
                  style: const TextStyle(
                      color: _fg, fontSize: 16, fontWeight: FontWeight.w500)),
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
```

- [ ] **Step 4: Run the test — it passes**

Run: `flutter test test/result_share_card_test.dart`
Expected: 1 test passes.

- [ ] **Step 5: Verify analyze + full suite**

Run: `flutter analyze`
Expected: 0 issues.

Run: `flutter test`
Expected: 38 tests pass (37 + 1 new).

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/result_share_card.dart test/result_share_card_test.dart
git commit -m "feat: ResultShareCard — dark export-only settlement card"
```

---

## Task 5: Wire the "Share result" button + image capture

**Files:**
- Modify: `lib/screens/host_result_screen.dart`

- [ ] **Step 1: Add imports**

At the top of `lib/screens/host_result_screen.dart`, add these imports (keep the existing ones):

```dart
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import '../models/room.dart';
import '../widgets/result_share_card.dart';
```

(The `../models/room.dart` import returns because `_shareImage` takes a `Room` parameter.)

- [ ] **Step 2: Add the `_shareImage` method**

Inside the `HostResultScreen` class, above `build`, add:

```dart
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
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(t.shareFailed)));
    }
  }
```

Notes:
- `ScreenshotController().captureFromWidget(...)` renders a widget that is NOT in the live tree, so no `Offstage`/`Overlay` plumbing is needed. Passing `context:` lets the captured widget inherit `Theme`, `Directionality`, and `Localizations` (the card calls `AppLocalizations.of(context)`).
- `messenger` is captured before the first `await` so the error path doesn't touch a possibly-deactivated `context`.
- `captureFromWidget` returns `Uint8List`; `writeAsBytes` accepts it directly.
- `XFile` is exported by `package:share_plus/share_plus.dart`.
- API note: `Share.shareXFiles(...)` is correct for `share_plus` 10.x (the caret-pinned range). If `pub` resolved a newer major where `Share.shareXFiles` is deprecated, use `SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: t.shareCardCaption(room.code)))` instead — report the substitution as a concern.

- [ ] **Step 3: Add the button to the build method**

In `build`, find the trailing button block:

```dart
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: textBuf.toString())),
              child: Text(t.buttonCopyAsText),
            ),
```

Replace it with the Share button (primary) above the Copy button (secondary):

```dart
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
```

- [ ] **Step 4: Verify analyze + full suite**

Run: `flutter analyze`
Expected: 0 issues.

Run: `flutter test`
Expected: 38 tests pass (no new tests; the share path is verified on-device in Task 6).

- [ ] **Step 5: Commit**

```bash
git add lib/screens/host_result_screen.dart
git commit -m "feat: Share result button captures settlement card and opens share sheet"
```

---

## Task 6: Manual on-device smoke test (user runs)

This task has no code — it verifies the share flow on real hardware (image capture and the share sheet can't be exercised in `flutter test`).

- [ ] **Step 1: Build and install the release (or run debug) on the iPhone**

Run: `flutter build ios --release` then `flutter install --release -d <device-id>`
(or `flutter run -d <device-id>` for a debug session)
Expected: app launches.

- [ ] **Step 2: Reach a settlement**

Create a room, submit host numbers, have one or two browser players join + submit so totals conserve (e.g. host 1 buy-in / 1500 chips, player 1 buy-in / 500 chips), then Settle. The result screen appears.

- [ ] **Step 3: Tap "Share result"**

Expected: a brief render, then the iOS share sheet opens showing a **dark settlement card image** — ColorUp wordmark, room code, config line, each player's net (green/red) with their receives/pays, and the "Settled with ColorUp" footer.

- [ ] **Step 4: Save Image**

In the share sheet tap **Save Image**. Expected: the photo-library permission prompt appears using the new usage string; after allowing, the image lands in Photos. (If the app crashes here, `NSPhotoLibraryAddUsageDescription` is missing from Info.plist — Task 1 Step 3.)

- [ ] **Step 5: Share to a chat app**

Share the image to WeChat or Messages. Expected: a crisp (3×), legible card; every active player's net and transfers are present and correct; absent / not-submitted players are not shown.

- [ ] **Step 6: Chinese locale**

Switch the host language to 中文 (language picker), settle a fresh room, tap Share result. Expected: card text is Chinese — "房间 1234", config line, "由 ColorUp 结算" footer, RECEIVES/PAYS labels localized.

- [ ] **Step 7: Long roster**

With 5+ active players, tap Share result. Expected: the card grows tall and the full roster is captured (not clipped to the screen height).

- [ ] **Step 8: No commit unless something needs fixing**

If a step fails, report which one and what you saw.

---

## Final Verification Checklist

- [ ] `flutter analyze` — 0 errors, 0 warnings.
- [ ] `flutter test` — 38/38 pass.
- [ ] Manual smoke test (Task 6) passed on a real device: image renders, saves, shares; correct in both locales; long rosters not clipped.
- [ ] `git log --oneline` — every code task has a commit.

---

## Out of scope (future)

- Migrating the embedded server's `_resultViewModel` to `buildResultCards` (same math, deliberately left for a focused follow-up).
- Per-player images; light-theme card variant; browser-side image generation for still-present players; provisional net at submit time.
