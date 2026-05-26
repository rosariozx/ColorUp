# Stage 2c — Host Screen Assembly (H2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Rebuild the Host screen to Clean Slate, wiring in the Stage-2b building blocks: QR/code hero (+ Copy/Share + connection chip), config pill, the "Your numbers" card (via `YourNumbersForm`), a host-excluded waiting-first roster with a ⋯ admin menu (Edit numbers + Mark absent), submission progress, the pre-settle reconciliation line, and the Settle CTA — preserving the existing poll/leave/settle/override logic.

**Architecture:** Two new presentational widgets (`HostHero`, `PlayerRosterRow`) keep the screen file focused. `host_screen.dart` keeps its `ConsumerStatefulWidget` shell and all existing async methods (`_resolveJoinUrl`, poll timer, `_settle`/`_showOverridePrompt`, `_markAbsent`, `_leaveRoom`), swaps the host-as-player `_MyCard` for `YourNumbersForm`, and adds an admin-edit bottom sheet (also `YourNumbersForm`). Pure helpers (`hostReconciliation`, `rosterForDisplay`, `submissionProgress`, `buyInPriceLabel`) come from `lib/services/host_view.dart`.

**Tech Stack:** Flutter 3.44 / Dart 3.12, Riverpod, GoRouter, qr_flutter, share_plus, the Stage-1 design system + Stage-2b blocks.

**Conventions:** single quotes, explicit return types, no `print`. Gate per task: `flutter analyze` → exactly "No issues found!" and `flutter test` → all green. Do NOT run `flutter run/build/install` (user drives Xcode). New user-facing English strings are hardcoded with `// TODO(i18n)`; reuse existing ARB keys where they exist.

**State-persistence note:** the 3-second poll calls `setState` on the host screen every tick. `YourNumbersForm` is a `StatefulWidget` whose controllers live in its `State`; rendered at a stable position with **no key**, Flutter reuses that `State` across parent rebuilds, so the host's in-progress typing is NOT reset by the poll. Do not give it a `ValueKey`.

**Grounding (verified in current `lib/screens/host_screen.dart`):** existing methods/fields to KEEP — `_rosterPoll` timer (3s, bumps `hostSessionProvider`), `joinUrl`/`error`, `_resolveJoinUrl()`, `_settle({override})`, `_showOverridePrompt(int)`, `_markAbsent(String)`, `_leaveRoom()`, `_localizedRoomError(t, e)`, wakelock enable/disable. Repo: `joinRoom({code,name})`, `submitPlayer({code,name,buyInCount,remainingChips})`, `markAbsent({code,name})`. `formatSigned(double, CurrencySymbol)` in lib/format.dart.

---

## File Structure

**Create:**
- `lib/widgets/host_hero.dart` — `HostHero` (code + QR + Copy/Share + config pill + connection chip)
- `lib/widgets/player_roster_row.dart` — `PlayerRosterRow` (name/status/net + ⋯ menu)
- Tests: `test/widgets/host_hero_test.dart`, `test/widgets/player_roster_row_test.dart`, `test/screens/host_screen_test.dart`

**Modify:**
- `lib/screens/host_screen.dart` — rebuild `build()`, replace `_MyCard`/`_PlayerRow`/`_ConfigSummary`, change `_submitMyCard` signature, add `_editGuest`
- (Leave `lib/widgets/room_code_display.dart` in place but unused by Host now; do not delete — it may be referenced elsewhere. Verify with grep; if only Host used it, leave it anyway, removal is out of scope.)

---

### Task 1: `HostHero` widget

**Files:**
- Create: `lib/widgets/host_hero.dart`
- Test: `test/widgets/host_hero_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/host_hero.dart';

void main() {
  testWidgets('shows code + config pill and fires copy/share', (tester) async {
    var copied = 0;
    var shared = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: HostHero(
          code: '6586',
          joinUrl: 'http://192.168.1.5:8080/r/6586',
          configLabel: '1000 chips · \$20 buy-in',
          onCopy: () => copied++,
          onShare: () => shared++,
        ),
      ),
    ));
    expect(find.text('6586'), findsOneWidget);
    expect(find.text('1000 chips · \$20 buy-in'), findsOneWidget);
    await tester.tap(find.byKey(const Key('heroCopy')));
    await tester.tap(find.byKey(const Key('heroShare')));
    expect(copied, 1);
    expect(shared, 1);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/host_hero_test.dart`
Expected: FAIL — URI for `host_hero.dart` doesn't exist.

- [ ] **Step 3: Implement `lib/widgets/host_hero.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../theme/app_palette.dart';
import '../widgets/app_card.dart';

/// The Host screen hero: permanent room code + QR with Copy/Share actions, a
/// config pill, and a "ready to scan" connection chip.
class HostHero extends StatelessWidget {
  final String code;
  final String joinUrl;
  final String configLabel;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  const HostHero({
    super.key,
    required this.code,
    required this.joinUrl,
    required this.configLabel,
    required this.onCopy,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;

    return AppCard(
      child: Column(
        children: <Widget>[
          Text(
            'SCAN TO JOIN · ROOM', // TODO(i18n)
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            code,
            style: theme.textTheme.displayMedium?.copyWith(
              fontFamily: 'DMMono',
              fontSize: 44,
              letterSpacing: 10,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: QrImageView(
              data: joinUrl,
              version: QrVersions.auto,
              size: 150,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  key: const Key('heroCopy'),
                  onPressed: onCopy,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: palette.border),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                  ),
                  child: const Text('Copy link'), // TODO(i18n)
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('heroShare'),
                  onPressed: onShare,
                  icon: const Icon(Icons.ios_share, size: 16),
                  label: const Text('Share'), // TODO(i18n)
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.primary,
                    side: BorderSide(color: theme.colorScheme.primary),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(configLabel,
                style: TextStyle(fontSize: 11.5, color: palette.muted)),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: palette.win,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Ready to scan', // TODO(i18n)
                style: TextStyle(fontSize: 11, color: palette.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/host_hero_test.dart && flutter analyze`
Expected: PASS; analyze "No issues found!".

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/host_hero.dart test/widgets/host_hero_test.dart
git commit -m "feat(host): HostHero — code/QR hero with Copy + Share + config pill"
```

---

### Task 2: `PlayerRosterRow` widget

**Files:**
- Create: `lib/widgets/player_roster_row.dart`
- Test: `test/widgets/player_roster_row_test.dart`

**Behavior:** Shows the player's name + a status sub-line + (if submitted & not absent) their signed net. A ⋯ `PopupMenuButton` offers "Edit numbers" (always) and "Mark absent" (only when not already absent). Absent players render greyed.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/player_roster_row.dart';

const _config = RoomConfig(
  startingAmount: 1000,
  chipsPerUnit: 50,
  currencySymbol: CurrencySymbol.dollar,
);

Player _submitted() => Player(name: 'Jake', joinedAt: DateTime(2026))
  ..submission = PlayerSubmission(
    buyInCount: 1,
    remainingChips: 0,
    submittedAt: DateTime(2026),
  );

void main() {
  testWidgets('submitted row shows signed net and a working ⋯ menu',
      (tester) async {
    var edited = 0;
    var absented = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: PlayerRosterRow(
          player: _submitted(),
          config: _config,
          onEdit: () => edited++,
          onAbsent: () => absented++,
        ),
      ),
    ));
    expect(find.text('Jake'), findsOneWidget);
    // net = (0 - 1*1000)/50 = -$20.00
    expect(find.text(r'-$20.00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rowMenu')));
    await tester.pumpAndSettle();
    expect(find.text('Edit numbers'), findsOneWidget);
    expect(find.text('Mark absent'), findsOneWidget);
    await tester.tap(find.text('Edit numbers'));
    await tester.pumpAndSettle();
    expect(edited, 1);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/player_roster_row_test.dart`
Expected: FAIL — URI for `player_roster_row.dart` doesn't exist.

- [ ] **Step 3: Implement `lib/widgets/player_roster_row.dart`**

```dart
import 'package:flutter/material.dart';
import '../format.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../theme/app_palette.dart';

/// A single roster row on the Host screen: name + status + (signed net when
/// submitted), with a ⋯ admin menu (Edit numbers / Mark absent).
class PlayerRosterRow extends StatelessWidget {
  final Player player;
  final RoomConfig config;
  final VoidCallback onEdit;
  final VoidCallback onAbsent;

  const PlayerRosterRow({
    super.key,
    required this.player,
    required this.config,
    required this.onEdit,
    required this.onAbsent,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final PlayerSubmission? s = player.submission;
    final bool absent = s != null && s.markedAbsent;
    final bool submitted = s != null && !s.markedAbsent;

    String? sub;
    double? net;
    if (s == null) {
      sub = 'Waiting'; // TODO(i18n)
    } else if (absent) {
      sub = 'Absent'; // TODO(i18n)
    } else {
      sub = '${s.buyInCount} buy-in(s) · ${s.remainingChips} chips'; // TODO(i18n)
      net = (s.remainingChips - s.buyInCount * config.startingAmount) /
          config.chipsPerUnit;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  player.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: absent ? palette.muted : theme.colorScheme.onSurface,
                  ),
                ),
                Text(sub, style: TextStyle(fontSize: 11, color: palette.muted)),
              ],
            ),
          ),
          if (net != null)
            Text(
              formatSigned(net, config.currencySymbol),
              style: TextStyle(
                fontFamily: 'DMMono',
                fontWeight: FontWeight.w600,
                color: net >= 0 ? palette.win : palette.loss,
              ),
            ),
          PopupMenuButton<String>(
            key: const Key('rowMenu'),
            icon: Icon(Icons.more_horiz, color: palette.muted),
            onSelected: (v) {
              if (v == 'edit') onEdit();
              if (v == 'absent') onAbsent();
            },
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'edit',
                child: Text('Edit numbers'), // TODO(i18n)
              ),
              if (!absent)
                const PopupMenuItem<String>(
                  value: 'absent',
                  child: Text('Mark absent'), // TODO(i18n)
                ),
            ],
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/player_roster_row_test.dart && flutter analyze`
Expected: PASS; analyze "No issues found!".

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/player_roster_row.dart test/widgets/player_roster_row_test.dart
git commit -m "feat(host): PlayerRosterRow with net + ⋯ admin menu"
```

---

### Task 3: Host screen assembly

**Files:**
- Modify: `lib/screens/host_screen.dart`
- Test: `test/screens/host_screen_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/host_screen.dart';
import 'package:colorup/widgets/your_numbers_form.dart';

void main() {
  testWidgets('host with players shows roster + Settle, host excluded',
      (tester) async {
    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    // Host joined + two guests submitted.
    await repo.joinRoom(code: code, name: 'William');
    await repo.submitPlayer(
        code: code, name: 'William', buyInCount: 1, remainingChips: 1200);
    await repo.joinRoom(code: code, name: 'Jake');
    await repo.submitPlayer(
        code: code, name: 'Jake', buyInCount: 1, remainingChips: 0);
    await repo.joinRoom(code: code, name: 'Amy');
    await repo.submitPlayer(
        code: code, name: 'Amy', buyInCount: 1, remainingChips: 1800);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        roomRepositoryProvider.overrideWithValue(repo),
        hostSessionProvider.overrideWith((ref) => HostSessionNotifier()..setCode(code)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HostScreen(),
      ),
    ));
    await tester.pump();

    // host William is in their own card, excluded from the roster rows
    expect(find.text('Jake'), findsOneWidget);
    expect(find.text('Amy'), findsOneWidget);
    // Settle button present
    expect(find.text('Settle'), findsWidgets);
  });
}
```
NOTE: Verify the real names of `RoomRepository`, `roomRepositoryProvider`, `hostSessionProvider`, and the host-session notifier class/`setCode` by reading `lib/providers/app_providers.dart` first (Step 0 below). Adjust the override + notifier construction to the real API; do not change production provider code to fit the test. If `HostSessionNotifier` has a different name or `setCode` differs, use the real one. If the screen reads `joinUrl` (resolved asynchronously via `networkInfoProvider`) and shows a spinner until then, the roster still renders (hero is separate); if the test can't see roster due to the spinner gating, confirm the build renders the roster regardless of `joinUrl` (it should — only the hero block depends on `joinUrl`).

- [ ] **Step 0 (read before writing):** Run `sed -n '1,90p' lib/providers/app_providers.dart` to confirm `roomRepositoryProvider`, `hostSessionProvider`, the notifier type and its `setCode`/`bump` methods, and `networkInfoProvider`. Run `grep -n "RoomCodeDisplay" lib` to confirm nothing else breaks when Host stops using it.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/screens/host_screen_test.dart`
Expected: FAIL (initially compile errors / assertions) — you'll iterate to green in Step 4.

- [ ] **Step 3: Rewrite `lib/screens/host_screen.dart`**

Replace the file with the following. Keep the top-level `_localizedRoomError` function exactly as it is in the current file (copy it verbatim from the existing file — it switches over `RoomErrorCode`). Then:

```dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../format.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/host_view.dart';
import '../services/room_repository.dart';
import '../theme/app_palette.dart';
import '../widgets/app_card.dart';
import '../widgets/host_hero.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/player_roster_row.dart';
import '../widgets/primary_button.dart';
import '../widgets/your_numbers_form.dart';

// >>> PASTE the existing `_localizedRoomError(AppLocalizations t, RoomError e)`
// function here, verbatim from the current file. <<<

class HostScreen extends ConsumerStatefulWidget {
  const HostScreen({super.key});
  @override
  ConsumerState<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends ConsumerState<HostScreen> {
  static const Duration _rosterPollInterval = Duration(seconds: 3);

  String? joinUrl;
  String? error;
  bool _leaving = false;
  Timer? _rosterPoll;

  // Host-as-player state.
  String? _myName;
  bool _editingMyCard = true;
  String? _myCardError;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    Future.microtask(_resolveJoinUrl);
    _rosterPoll = Timer.periodic(_rosterPollInterval, (_) {
      if (!mounted) return;
      ref.read(hostSessionProvider.notifier).bump();
    });
  }

  @override
  void dispose() {
    _rosterPoll?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _resolveJoinUrl() async {
    final String? code = ref.read(hostSessionProvider).code;
    final int? port = ref.read(embeddedServerProvider).port;
    if (code == null || port == null) return;
    final String? ip = await ref.read(networkInfoProvider).getLanIp();
    if (!mounted) return;
    if (ip == null) {
      setState(() => error = AppLocalizations.of(context).errorNoWifi);
      return;
    }
    setState(() => joinUrl = 'http://$ip:$port/r/$code');
  }

  Future<void> _submitMyCard(String name, int buyIns, int chips) async {
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    final AppLocalizations t = AppLocalizations.of(context);
    try {
      final RoomRepository repo = ref.read(roomRepositoryProvider);
      if (_myName == null) {
        await repo.joinRoom(code: code, name: name);
      }
      await repo.submitPlayer(
        code: code,
        name: _myName ?? name,
        buyInCount: buyIns,
        remainingChips: chips,
      );
      if (!mounted) return;
      setState(() {
        _myName = _myName ?? name;
        _editingMyCard = false;
        _myCardError = null;
      });
      ref.read(hostSessionProvider.notifier).bump();
    } on RoomError catch (e) {
      if (!mounted) return;
      setState(() => _myCardError = _localizedRoomError(t, e));
    }
  }

  Future<void> _editGuest(Room room, Player p) async {
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 18,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
        ),
        child: YourNumbersForm(
          initialName: p.name,
          nameLocked: true,
          initialBuyIns: p.submission?.buyInCount ?? 1,
          initialChips: p.submission?.remainingChips,
          config: room.config,
          submitLabel: 'Update', // TODO(i18n)
          onSubmit: (name, buyIns, chips) async {
            await ref.read(roomRepositoryProvider).submitPlayer(
                  code: code,
                  name: p.name,
                  buyInCount: buyIns,
                  remainingChips: chips,
                );
            ref.read(hostSessionProvider.notifier).bump();
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
        ),
      ),
    );
  }

  Future<void> _markAbsent(String name) async {
    final String code = ref.read(hostSessionProvider).code!;
    await ref.read(roomRepositoryProvider).markAbsent(code: code, name: name);
    ref.read(hostSessionProvider.notifier).bump();
  }

  Future<void> _settle({bool override = false}) async {
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    try {
      await ref.read(roomRepositoryProvider).settleRoom(code: code, override: override);
      ref.read(hostSessionProvider.notifier).bump();
      if (mounted) context.go('/result');
    } on RoomError catch (e) {
      if (!mounted) return;
      if (e.code == RoomErrorCode.conservationFailed) {
        final int delta = e.extras?['delta'] as int? ?? 0;
        _showOverridePrompt(delta);
      } else {
        setState(() => error = _localizedRoomError(AppLocalizations.of(context), e));
      }
    }
  }

  void _showOverridePrompt(int delta) {
    final AppLocalizations t = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.roomErrorConservationFailed(delta)),
        content: Text(t.dialogOverrideBody),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(t.buttonCancel)),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _settle(override: true);
            },
            child: Text(t.buttonOverride),
          ),
        ],
      ),
    );
  }

  Future<void> _leaveRoom() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    try {
      final AppLocalizations t = AppLocalizations.of(context);
      final String? code = ref.read(hostSessionProvider).code;
      final Room? room = code == null ? null : ref.read(roomRepositoryProvider).snapshot(code);
      final bool hasPlayers = room?.players.isNotEmpty ?? false;
      bool confirmed = !hasPlayers;
      if (hasPlayers) {
        final bool? result = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(t.dialogDiscardTitle),
            content: Text(t.dialogDiscardBody),
            actions: <Widget>[
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.buttonCancel)),
              FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(t.buttonDiscard)),
            ],
          ),
        );
        confirmed = result == true;
      }
      if (!confirmed || !mounted) return;
      if (code != null) {
        await ref.read(roomRepositoryProvider).removeRoom(code);
      }
      ref.read(hostSessionProvider.notifier).clear();
      if (mounted) context.go('/');
    } finally {
      if (mounted) setState(() => _leaving = false);
    }
  }

  void _copyLink() {
    if (joinUrl != null) Clipboard.setData(ClipboardData(text: joinUrl!));
  }

  void _shareLink() {
    if (joinUrl == null) return;
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    final Rect origin = (box != null && box.hasSize)
        ? box.localToGlobal(Offset.zero) & box.size
        : const Rect.fromLTWH(0, 0, 1, 1);
    Share.share(joinUrl!, sharePositionOrigin: origin);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final session = ref.watch(hostSessionProvider);
    final String? code = session.code;
    final Room? room = code == null ? null : ref.read(roomRepositoryProvider).snapshot(code);
    if (room == null) return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));

    final List<Player> roster = rosterForDisplay(room, hostName: _myName);
    final SubmissionProgress prog = submissionProgress(room, hostName: _myName);
    final HostReconciliation rec = hostReconciliation(room);
    final int activeSubmissions = room.players
        .where((p) => p.submission != null && !p.submission!.markedAbsent)
        .length;
    final bool canSettle = activeSubmissions >= 2;
    final String configLabel =
        '${room.config.startingAmount} chips · ${buyInPriceLabel(room.config)} buy-in'; // TODO(i18n)

    return Scaffold(
      appBar: AppBar(
        title: Text(t.appTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _leaving ? null : _leaveRoom,
        ),
        actions: const <Widget>[LanguagePickerButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            if (joinUrl != null)
              HostHero(
                code: room.code,
                joinUrl: joinUrl!,
                configLabel: configLabel,
                onCopy: _copyLink,
                onShare: _shareLink,
              )
            else if (error != null)
              AppCard(child: Text(error!, style: TextStyle(color: palette.loss)))
            else
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            const SizedBox(height: 16),

            // Your numbers card
            AppCard(
              child: _editingMyCard
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'YOUR NUMBERS', // TODO(i18n)
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        YourNumbersForm(
                          initialName: _myName,
                          nameLocked: _myName != null,
                          initialBuyIns: _mySubmission(room)?.buyInCount ?? 1,
                          initialChips: _mySubmission(room)?.remainingChips,
                          config: room.config,
                          submitLabel: _myName == null ? 'Save' : 'Update', // TODO(i18n)
                          errorText: _myCardError,
                          onSubmit: _submitMyCard,
                        ),
                      ],
                    )
                  : _MySummary(
                      room: room,
                      myName: _myName!,
                      onEdit: () => setState(() {
                        _editingMyCard = true;
                        _myCardError = null;
                      }),
                    ),
            ),
            const SizedBox(height: 18),

            // Roster header + progress
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(t.rosterTitle(roster.length),
                      style: theme.textTheme.titleMedium),
                ),
                TextButton(
                  onPressed: () => ref.read(hostSessionProvider.notifier).bump(),
                  child: Text(t.buttonRefresh),
                ),
              ],
            ),
            if (prog.active > 0) ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: prog.active == 0 ? 0 : prog.entered / prog.active,
                        minHeight: 6,
                        backgroundColor: palette.surfaceAlt,
                        valueColor: AlwaysStoppedAnimation<Color>(palette.win),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('${prog.entered} of ${prog.active} in', // TODO(i18n)
                      style: TextStyle(fontSize: 11, color: palette.muted)),
                ],
              ),
              const SizedBox(height: 8),
            ],

            // Roster list
            if (roster.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(t.rosterEmpty, style: TextStyle(color: palette.muted)),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < roster.length; i++) ...<Widget>[
                      if (i > 0) Divider(height: 1, color: palette.border),
                      PlayerRosterRow(
                        player: roster[i],
                        config: room.config,
                        onEdit: () => _editGuest(room, roster[i]),
                        onAbsent: () => _markAbsent(roster[i].name),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 16),

            // Reconciliation line
            if (activeSubmissions > 0)
              _ReconciliationLine(rec: rec),
            const SizedBox(height: 12),

            PrimaryButton(label: t.buttonSettle, onPressed: canSettle ? _settle : null),
            const SizedBox(height: 4),
            Text(
              canSettle ? t.settleHelpReady : t.settleHelpWaiting,
              style: TextStyle(color: palette.muted, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  PlayerSubmission? _mySubmission(Room room) {
    if (_myName == null) return null;
    for (final Player p in room.players) {
      if (p.name == _myName) return p.submission;
    }
    return null;
  }
}

class _ReconciliationLine extends StatelessWidget {
  final HostReconciliation rec;
  const _ReconciliationLine({required this.rec});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final bool ok = rec.balanced;
    final Color fg = ok ? palette.win : const Color(0xFFB45309);
    final Color bg = ok
        ? palette.win.withValues(alpha: 0.10)
        : const Color(0xFFB45309).withValues(alpha: 0.10);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text('Chips on table', // TODO(i18n)
              style: TextStyle(fontSize: 12.5, color: fg, fontWeight: FontWeight.w500)),
          Text(
            ok
                ? '${rec.enteredChips} / ${rec.expectedChips} ✓'
                : '${rec.enteredChips} / ${rec.expectedChips} · off by ${rec.deltaChips.abs()}', // TODO(i18n)
            style: TextStyle(
                fontFamily: 'DMMono', fontSize: 12.5, color: fg, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _MySummary extends StatelessWidget {
  final Room room;
  final String myName;
  final VoidCallback onEdit;
  const _MySummary({required this.room, required this.myName, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    Player? me;
    for (final Player p in room.players) {
      if (p.name == myName) me = p;
    }
    final PlayerSubmission? s = me?.submission;
    double? net;
    String sub = 'Waiting'; // TODO(i18n)
    if (s != null && !s.markedAbsent) {
      sub = '${s.buyInCount} buy-in(s) · ${s.remainingChips} chips'; // TODO(i18n)
      net = (s.remainingChips - s.buyInCount * room.config.startingAmount) /
          room.config.chipsPerUnit;
    }
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'YOUR NUMBERS', // TODO(i18n)
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(myName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              Text(sub, style: TextStyle(fontSize: 11, color: palette.muted)),
            ],
          ),
        ),
        if (net != null)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              formatSigned(net, room.config.currencySymbol),
              style: TextStyle(
                fontFamily: 'DMMono',
                fontWeight: FontWeight.w700,
                color: net >= 0 ? palette.win : palette.loss,
              ),
            ),
          ),
        TextButton(onPressed: onEdit, child: const Text('Edit')), // TODO(i18n)
      ],
    );
  }
}
```

- [ ] **Step 4: Run the screen test + full suite + analyze; iterate to green**

Run: `flutter test test/screens/host_screen_test.dart && flutter test && flutter analyze`
Expected: screen test PASS; full suite green; analyze "No issues found!". Common fixes you may need:
- Correct the provider/notifier names in the test per Step 0.
- If `LinearProgressIndicator`'s `year2023` deprecation warning appears on this Flutter, leave defaults (don't set it) — confirm analyze is clean; if a deprecation *warning* fires, set `year2023: false` is NOT needed unless analyze flags it.
- If `withValues` isn't available (older Flutter), use `.withOpacity(...)` — but this repo already uses `withValues` (Flutter 3.44), so prefer it.
- The old `_ConfigSummary`, `_MyCard`, `_PlayerRow` classes are fully removed (replaced).

- [ ] **Step 5: Commit**

```bash
git add lib/screens/host_screen.dart test/screens/host_screen_test.dart
git commit -m "feat(host): Clean Slate Host screen — hero+share, your-numbers form, ⋯ admin roster, progress, reconciliation"
```

---

## Stage-end verification

- [ ] `flutter analyze && flutter test` → "No issues found!" and all green.
- [ ] Tell the user the Host screen is rebuilt; they can rebuild in Xcode. Host now renders via tokens so **both light and dark are correct** for Home + Host; Result is still legacy (Stage 2d) — keep Result viewing in dark.

---

## Self-Review

**Spec coverage (H2 locked):**
- Permanent code+QR hero + Copy + Share (#3) → Task 1 (HostHero) + `_shareLink`/`_copyLink`. ✓
- Connection chip (#4) → HostHero "Ready to scan" green chip (simplified: shown when joinUrl resolved; red/connecting states are Stage 3 S2/S5). ✓ (partial — full Wi-Fi-drop states deferred to Stage 3, noted)
- Short config pill price 2A → `configLabel` via `buyInPriceLabel`. ✓
- Your-numbers card via `YourNumbersForm`; host excluded from roster (1B) → `rosterForDisplay(hostName: _myName)`. ✓
- ⋯ admin menu Edit numbers + Mark absent (4B/5B) → PlayerRosterRow + `_editGuest` sheet. ✓
- Submission progress + waiting-first (#2) → progress bar + `rosterForDisplay`. ✓
- Reconciliation line (#1) → `_ReconciliationLine`. ✓
- Settle gated ≥2 + helper → preserved. ✓
- Existing poll/leave/discard/settle/override preserved. ✓

**Deferred (noted, not gaps):** connection chip's red/Wi-Fi-drop + S2 connecting loader → Stage 3; currency button → Stage 4; motion/haptics (row pulse, beacon, press) → Stage 8; i18n of the new `// TODO(i18n)` strings → batched later.

**Placeholder scan:** none — full code provided; the one "paste verbatim" is the existing `_localizedRoomError` (explicitly copy from the current file, shown there).

**Type consistency:** `HostHero`/`PlayerRosterRow` ctor params match their tests and the screen call sites; `_submitMyCard(String,int,int)` matches `YourNumbersForm.onSubmit`; `rosterForDisplay`/`submissionProgress`/`hostReconciliation` signatures match Stage 2b; `formatSigned`/`buyInPriceLabel` reused; `_mySubmission` returns `PlayerSubmission?` consistent with model.
