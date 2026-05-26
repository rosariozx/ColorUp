# Stage 2d — Result Screen (H3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`).

**Goal:** Rebuild the Result screen to Clean Slate: ✓ "All settled" header (+ room/date/config), 🏆 winner banner + superlatives, Pot/Players/Transfers stats, expandable Standings, a consolidated Settle-up list, an "all square" state, and a Share/Done footer — reusing the existing share-image capture.

**Architecture:** One pure helper (`resultSummary`) added to `lib/services/result_view.dart` (winner/biggest-loss/most-buy-ins/pot/counts/allSquare), one expandable widget (`StandingRow`), and a rebuilt `lib/screens/host_result_screen.dart`. The existing `_shareImage` (off-screen `RepaintBoundary` capture of `ResultShareCard`) and the clipboard text builder are preserved and surfaced via a Share action sheet.

**Tech Stack:** Flutter 3.44 / Dart 3.12, Riverpod, share_plus, the Stage-1 design system.

**Conventions:** single quotes, explicit return types, no `print`. Gate per task: `flutter analyze` → exactly "No issues found!" and `flutter test` → all green. Do NOT run `flutter run/build/install`. New strings hardcoded with `// TODO(i18n)`; reuse existing ARB keys.

**Grounding (verified):**
- `buildResultCards(room)` → `List<ResultCardData>{name, double netMoney, List<Transfer> paying, List<Transfer> receiving}`, sorted by `netMoney` descending, active submitters only.
- `Transfer{String from, String to, double amount}`. `room.settlement` is `Settlement?{List<Transfer> transfers, int? adjustmentChips}`. `room.createdAt` is the timestamp. `room.config` has `startingAmount`(int), `chipsPerUnit`(double), `currencySymbol`.
- `formatSigned`/`formatMoney(double, CurrencySymbol)` in lib/format.dart.
- Existing screen `host_result_screen.dart` has `_shareImage(BuildContext, Room)` (KEEP verbatim) and builds a clipboard `textBuf` (move into a `_resultText` method). ARB keys available: `resultAppBar`, `resultRoomLabel(code)`, `buttonShareResult`, `buttonCopyAsText`, `clipboardHeader(code)`, `clipboardReceivesLine(amount, from)`, `clipboardPaysLine(amount, to)`, `adjustmentNote(chips)`.

---

## File Structure

**Create:** `lib/widgets/standing_row.dart`; tests `test/services/result_summary_test.dart`, `test/widgets/standing_row_test.dart`, `test/screens/host_result_screen_test.dart`.
**Modify:** `lib/services/result_view.dart` (append `ResultSummary` + `resultSummary`); `lib/screens/host_result_screen.dart` (rebuild `build`, keep `_shareImage`).

---

### Task 1: `resultSummary` helper

**Files:** Modify `lib/services/result_view.dart`; Test `test/services/result_summary_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/result_view.dart';

Player _p(String n, int buyIns, int chips) =>
    Player(name: n, joinedAt: DateTime(2026))
      ..submission = PlayerSubmission(
          buyInCount: buyIns, remainingChips: chips, submittedAt: DateTime(2026));

Room _settled(List<Player> players, List<Transfer> transfers) => Room(
      code: '6586',
      createdAt: DateTime(2026, 5, 24, 21, 47),
      status: RoomStatus.settled,
      config: const RoomConfig(
          startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar),
      players: players,
      settlement: Settlement(transfers: transfers),
    );

void main() {
  test('summarizes winner, biggest loss, pot, counts', () {
    final room = _settled(
      [_p('William', 1, 1800), _p('Jake', 1, 0), _p('Mia', 1, 1200)],
      const [Transfer(from: 'Jake', to: 'William', amount: 16)],
    );
    final s = resultSummary(room);
    expect(s.allSquare, isFalse);
    expect(s.winner!.name, 'William'); // +$16
    expect(s.biggestLoss!.name, 'Jake'); // -$20
    expect(s.playerCount, 3);
    expect(s.transferCount, 1);
    expect(s.potChips, 3000); // 3 * 1000
    expect(s.potMoney, 60); // 3000/50
    expect(s.mostBuyIns, 1);
  });

  test('allSquare when there are no transfers', () {
    final room = _settled([_p('A', 1, 1000), _p('B', 1, 1000)], const []);
    final s = resultSummary(room);
    expect(s.allSquare, isTrue);
    expect(s.winner, isNull);
    expect(s.biggestLoss, isNull);
  });
}
```

- [ ] **Step 2: Run, expect FAIL:** `flutter test test/services/result_summary_test.dart`

- [ ] **Step 3: Append to `lib/services/result_view.dart`**

```dart
/// Top-line summary of a settled room for the Result header/banner/stats.
class ResultSummary {
  final ResultCardData? winner;
  final ResultCardData? biggestLoss;
  final String? mostBuyInsName;
  final int mostBuyIns;
  final int potChips;
  final double potMoney;
  final int playerCount;
  final int transferCount;
  final bool allSquare;

  const ResultSummary({
    required this.winner,
    required this.biggestLoss,
    required this.mostBuyInsName,
    required this.mostBuyIns,
    required this.potChips,
    required this.potMoney,
    required this.playerCount,
    required this.transferCount,
    required this.allSquare,
  });
}

ResultSummary resultSummary(Room room) {
  final List<ResultCardData> cards = buildResultCards(room);
  final List<Player> active = room.players
      .where((p) => p.submission != null && !p.submission!.markedAbsent)
      .toList();

  int potChips = 0;
  int mostBuyIns = 0;
  String? mostName;
  for (final Player p in active) {
    potChips += p.submission!.buyInCount * room.config.startingAmount;
    if (p.submission!.buyInCount > mostBuyIns) {
      mostBuyIns = p.submission!.buyInCount;
      mostName = p.name;
    }
  }

  final List<Transfer> transfers = room.settlement?.transfers ?? const <Transfer>[];
  final bool allSquare = transfers.isEmpty;

  return ResultSummary(
    winner: (cards.isNotEmpty && cards.first.netMoney > 0) ? cards.first : null,
    biggestLoss:
        (cards.isNotEmpty && cards.last.netMoney < 0) ? cards.last : null,
    mostBuyInsName: mostName,
    mostBuyIns: mostBuyIns,
    potChips: potChips,
    potMoney: room.config.chipsPerUnit == 0 ? 0 : potChips / room.config.chipsPerUnit,
    playerCount: active.length,
    transferCount: transfers.length,
    allSquare: allSquare,
  );
}
```
(Note: `result_view.dart` already imports `room.dart` and `transfer.dart`; `Player` comes from `room.dart`'s import chain — if `Player` isn't visible, add `import '../models/player.dart';`.)

- [ ] **Step 4: Run, expect PASS:** `flutter test test/services/result_summary_test.dart`
- [ ] **Step 5: Commit:** `git add lib/services/result_view.dart test/services/result_summary_test.dart && git commit -m "feat(result): resultSummary helper (winner/loss/pot/counts/allSquare)"`

---

### Task 2: `StandingRow` expandable widget

**Files:** Create `lib/widgets/standing_row.dart`; Test `test/widgets/standing_row_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/result_view.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/standing_row.dart';

void main() {
  testWidgets('shows net and expands to who-pays-whom on tap', (tester) async {
    const card = ResultCardData(
      name: 'Jake',
      netMoney: -20,
      paying: <Transfer>[Transfer(from: 'Jake', to: 'William', amount: 16)],
      receiving: <Transfer>[],
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: StandingRow(
          rank: 5,
          card: card,
          symbol: CurrencySymbol.dollar,
          maxAbsNet: 20,
        ),
      ),
    ));
    expect(find.text('Jake'), findsOneWidget);
    expect(find.text(r'-$20.00'), findsOneWidget);
    // detail hidden until tapped
    expect(find.textContaining('William'), findsNothing);
    await tester.tap(find.byKey(const Key('standingHeader')));
    await tester.pumpAndSettle();
    expect(find.textContaining('William'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run, expect FAIL:** `flutter test test/widgets/standing_row_test.dart`

- [ ] **Step 3: Implement `lib/widgets/standing_row.dart`**

```dart
import 'package:flutter/material.dart';
import '../format.dart';
import '../models/room.dart';
import '../models/transfer.dart';
import '../services/result_view.dart';
import '../theme/app_palette.dart';

/// A standings row: rank · avatar · name · signed net · net-bar; tap to expand
/// to who this player pays / receives from.
class StandingRow extends StatefulWidget {
  final int rank;
  final ResultCardData card;
  final CurrencySymbol symbol;
  final double maxAbsNet;
  final bool initiallyExpanded;

  const StandingRow({
    super.key,
    required this.rank,
    required this.card,
    required this.symbol,
    required this.maxAbsNet,
    this.initiallyExpanded = false,
  });

  @override
  State<StandingRow> createState() => _StandingRowState();
}

class _StandingRowState extends State<StandingRow> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final ResultCardData c = widget.card;
    final bool win = c.netMoney >= 0;
    final Color netColor = win ? palette.win : palette.loss;
    final double frac = widget.maxAbsNet <= 0
        ? 0
        : (c.netMoney.abs() / widget.maxAbsNet).clamp(0.0, 1.0);
    final String initial = c.name.isEmpty ? '?' : c.name.characters.first.toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InkWell(
          key: const Key('standingHeader'),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 16,
                  child: Text('${widget.rank}',
                      style: TextStyle(
                          fontFamily: 'DMMono', fontSize: 12, color: palette.muted)),
                ),
                CircleAvatar(
                  radius: 13,
                  backgroundColor: theme.colorScheme.primary,
                  child: Text(initial,
                      style: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'PlusJakartaSans',
                          fontWeight: FontWeight.w700,
                          fontSize: 11)),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(c.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 13.5)),
                          Text(formatSigned(c.netMoney, widget.symbol),
                              style: TextStyle(
                                  fontFamily: 'DMMono',
                                  fontWeight: FontWeight.w600,
                                  color: netColor)),
                        ],
                      ),
                      const SizedBox(height: 5),
                      _NetBar(frac: frac, win: win, color: netColor, track: palette.surfaceAlt),
                    ],
                  ),
                ),
                Icon(_open ? Icons.expand_less : Icons.expand_more,
                    size: 18, color: palette.muted),
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.fromLTRB(50, 0, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final Transfer t in c.receiving)
                  _DetailLine(
                      label: 'from ${t.from}', // TODO(i18n)
                      amount: formatMoney(t.amount, widget.symbol),
                      color: palette.win),
                for (final Transfer t in c.paying)
                  _DetailLine(
                      label: 'to ${t.to}', // TODO(i18n)
                      amount: formatMoney(t.amount, widget.symbol),
                      color: palette.loss),
              ],
            ),
          ),
      ],
    );
  }
}

class _NetBar extends StatelessWidget {
  final double frac;
  final bool win;
  final Color color;
  final Color track;
  const _NetBar({required this.frac, required this.win, required this.color, required this.track});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 4,
      child: Stack(
        children: <Widget>[
          Container(
            decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(3)),
          ),
          Align(
            alignment: win ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: frac == 0 ? 0.001 : frac,
              child: Container(
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  final String label;
  final String amount;
  final Color color;
  const _DetailLine({required this.label, required this.amount, required this.color});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label, style: TextStyle(fontSize: 12, color: palette.muted)),
          Text(amount,
              style: TextStyle(fontFamily: 'DMMono', fontSize: 12, color: color)),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run task test + analyze:** `flutter test test/widgets/standing_row_test.dart && flutter analyze` → PASS; "No issues found!".
- [ ] **Step 5: Commit:** `git add lib/widgets/standing_row.dart test/widgets/standing_row_test.dart && git commit -m "feat(result): StandingRow expandable standings row"`

---

### Task 3: Result screen rebuild

**Files:** Modify `lib/screens/host_result_screen.dart`; Test `test/screens/host_result_screen_test.dart`

- [ ] **Step 0 (read first):** Open the current `lib/screens/host_result_screen.dart`. You will KEEP the `_shareImage(BuildContext context, Room room)` method **verbatim** (the off-screen RepaintBoundary capture). Confirm `hostSessionProvider`, `roomRepositoryProvider` names (same as Host screen). Confirm the router path for Home is `'/'`.

- [ ] **Step 1: Write the failing test** → `test/screens/host_result_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/host_result_screen.dart';

void main() {
  testWidgets('shows winner, stats, standings, settle-up', (tester) async {
    final repo = RoomRepository();
    final code = await repo.createRoom(
        startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar);
    for (final n in ['William', 'Jake', 'Mia']) {
      await repo.joinRoom(code: code, name: n);
    }
    await repo.submitPlayer(code: code, name: 'William', buyInCount: 1, remainingChips: 1800);
    await repo.submitPlayer(code: code, name: 'Jake', buyInCount: 1, remainingChips: 0);
    await repo.submitPlayer(code: code, name: 'Mia', buyInCount: 1, remainingChips: 1200);
    await repo.settleRoom(code: code);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        roomRepositoryProvider.overrideWithValue(repo),
        hostSessionProvider.overrideWith((ref) => HostSessionNotifier()..setCode(code)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HostResultScreen(),
      ),
    ));
    await tester.pump();

    expect(find.textContaining('All settled'), findsOneWidget);
    expect(find.text('William', skipOffstage: false), findsWidgets);
    expect(find.text('Settle up', skipOffstage: false), findsOneWidget);
  });
}
```
NOTE: verify `HostSessionNotifier`/`setCode` names per Step 0; adjust if different.

- [ ] **Step 2: Run, expect FAIL** (assertions): `flutter test test/screens/host_result_screen_test.dart`

- [ ] **Step 3: Rewrite `lib/screens/host_result_screen.dart`.** Keep the imports it needs plus add: `../services/result_view.dart`, `../theme/app_palette.dart`, `../widgets/app_card.dart`, `../widgets/standing_row.dart`, `../widgets/primary_button.dart`, `../widgets/secondary_button.dart`, `../widgets/language_picker_button.dart`. **Paste the existing `_shareImage` method verbatim.** Use this structure (a `ConsumerWidget`):

```dart
// imports ... (dart:io, dart:ui as ui, material, rendering, services, l10n,
// flutter_riverpod, path_provider, share_plus, ../format.dart, ../models/room.dart,
// ../providers/app_providers.dart, ../services/result_view.dart, ../theme/app_palette.dart,
// ../widgets/app_card.dart, ../widgets/language_picker_button.dart,
// ../widgets/primary_button.dart, ../widgets/result_share_card.dart,
// ../widgets/secondary_button.dart, ../widgets/standing_row.dart, ../go_router via go_router)
import 'package:go_router/go_router.dart';
// ... etc

class HostResultScreen extends ConsumerWidget {
  const HostResultScreen({super.key});

  // >>> PASTE the existing `_shareImage(BuildContext context, Room room)` verbatim <<<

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
        '${room.config.startingAmount} chips · ${symbol.glyph}${(room.config.startingAmount / room.config.chipsPerUnit).toStringAsFixed(0)}'; // TODO(i18n)

    return Scaffold(
      appBar: AppBar(
        title: Text(t.resultAppBar),
        automaticallyImplyLeading: false,
        actions: const <Widget>[LanguagePickerButton()],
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
                  Text('All settled', // TODO(i18n)
                      style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 2),
                  Text('${t.resultRoomLabel(room.code)} · $dateLabel · $configLabel',
                      style: TextStyle(fontSize: 11, color: palette.muted)),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (summary.allSquare) ...<Widget>[
              AppCard(
                child: Column(
                  children: <Widget>[
                    Text('All square', style: theme.textTheme.titleMedium), // TODO(i18n)
                    const SizedBox(height: 4),
                    Text('Everyone broke even — nothing to settle.', // TODO(i18n)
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
                      const Text('🏆', style: TextStyle(fontSize: 20)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text('Biggest winner', // TODO(i18n)
                                style: TextStyle(color: Colors.white70, fontSize: 10)),
                            Text(summary.winner!.name,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontFamily: 'PlusJakartaSans',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15)),
                          ],
                        ),
                      ),
                      Text(formatSigned(summary.winner!.netMoney, symbol),
                          style: const TextStyle(
                              color: Colors.white,
                              fontFamily: 'DMMono',
                              fontWeight: FontWeight.w700,
                              fontSize: 15)),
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
                        label: 'Rough night', // TODO(i18n)
                        value: '${summary.biggestLoss!.name} ${formatSigned(summary.biggestLoss!.netMoney, symbol)}',
                      ),
                    ),
                  if (summary.biggestLoss != null && summary.mostBuyInsName != null)
                    const SizedBox(width: 8),
                  if (summary.mostBuyInsName != null)
                    Expanded(
                      child: _Superlative(
                        emoji: '🪙',
                        label: 'Most buy-ins', // TODO(i18n)
                        value: '${summary.mostBuyInsName} ×${summary.mostBuyIns}',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              // stats row
              Row(
                children: <Widget>[
                  Expanded(child: _Stat(label: 'Pot', value: '${summary.potChips}', sub: formatMoney(summary.potMoney, symbol))), // TODO(i18n)
                  const SizedBox(width: 8),
                  Expanded(child: _Stat(label: 'Players', value: '${summary.playerCount}', sub: '')), // TODO(i18n)
                  const SizedBox(width: 8),
                  Expanded(child: _Stat(label: 'Transfers', value: '${summary.transferCount}', sub: 'min')), // TODO(i18n)
                ],
              ),
              const SizedBox(height: 16),
              // standings
              Text('Standings', style: theme.textTheme.titleMedium), // TODO(i18n)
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
              Text('Settle up', style: theme.textTheme.titleMedium), // TODO(i18n)
              const SizedBox(height: 6),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < transfers.length; i++) ...<Widget>[
                      if (i > 0) Divider(height: 1, color: palette.border),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text('${transfers[i].from} → ${transfers[i].to}',
                                  style: const TextStyle(fontWeight: FontWeight.w500)),
                            ),
                            Text(formatMoney(transfers[i].amount, symbol),
                                style: const TextStyle(
                                    fontFamily: 'DMMono', fontWeight: FontWeight.w700)),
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
                        fontStyle: FontStyle.italic, fontSize: 12, color: palette.muted),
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
                child: const Text('Done'), // TODO(i18n)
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
                Text(label, style: TextStyle(fontSize: 9, color: palette.muted)),
                Text(value,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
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
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: <Widget>[
          Text(label.toUpperCase(),
              style: TextStyle(fontSize: 8, letterSpacing: 0.8, color: palette.muted)),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  fontFamily: 'DMMono', fontWeight: FontWeight.w700, fontSize: 15)),
          if (sub.isNotEmpty)
            Text(sub, style: TextStyle(fontSize: 9, color: palette.muted)),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run screen test + full suite + analyze; iterate to green.** `flutter test test/screens/host_result_screen_test.dart && flutter test && flutter analyze`. Fixes you may need: correct notifier name (Step 0); the old `result_share_card_test.dart` must still pass (you didn't change `ResultShareCard`); if `find.text('Settle up')` is offstage, the test already uses `skipOffstage: false`. Ensure analyze is exactly "No issues found!".

- [ ] **Step 5: Commit:** `git add lib/screens/host_result_screen.dart test/screens/host_result_screen_test.dart && git commit -m "feat(result): Clean Slate Result — header, winner+superlatives, stats, expandable standings, settle-up, share sheet, done"`

---

## Stage-end verification

- [ ] `flutter analyze && flutter test` → clean + green.
- [ ] Tell the user: all three host screens (Home/Host/Result) now render via tokens → **light AND dark are correct app-wide for the host**. Rebuild in Xcode in either mode.

## Self-Review

**Spec coverage (H3 locked):** ✓ header + room/date/config → header block; 🏆 winner banner → winner block; superlatives (💸 rough night, 🪙 most buy-ins) → `_Superlative` row; Pot/Players/Transfers → `_Stat` row; Standings compact→expand (A→B) → `StandingRow`; Settle-up consolidated list → transfers list; all-square → `summary.allSquare` branch; footer Share (primary) + Done→Home, Copy-as-text folded into Share's action sheet (`_openShareSheet`) → footer + sheet; override note → `adjustmentChips` line.
**Deferred (noted):** confetti + reveal stagger/pop → Stage 8 (motion); X4 share-image restyle keeps `ResultShareCard` as-is for now; i18n of `// TODO(i18n)` strings → later.
**Placeholder scan:** none; the one "paste verbatim" is the existing `_shareImage` (in the current file).
**Type consistency:** `resultSummary`/`ResultSummary` fields match the test; `StandingRow` ctor matches its test + screen call; `ResultCardData`/`Transfer` fields reused; `formatSigned`/`formatMoney` reused; `_done` uses `hostSessionProvider.notifier.clear()` + `context.go('/')`.
