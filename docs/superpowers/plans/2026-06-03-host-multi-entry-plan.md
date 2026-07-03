# Spec B — Host Enters For Multiple Players · Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the host screen's single-entry "Your numbers" card into an always-open, repeating "Add player" form so the host can key in any number of players (including 0-buy-in gifted-chip players); the host's own entry becomes a normal roster row badged via a remembered host-name pref; the row ⋯ menu becomes Edit + Remove.

**Architecture:** Manual add reuses the existing `joinRoom` + `submitPlayer` repo calls (already persist via `RoomStore` from Spec A). A new `removePlayer` repo method backs the Remove action. The shared `YourNumbersForm` is reused as the add form (name unlocked, buy-ins min 0, "Add to roster" label) and the parent clears + keeps it open instead of collapsing. The roster shows all players (host screen passes `hostName: null` to the existing view helpers). The `markedAbsent` field stays for on-disk back-compat; only its UI action + repo method are removed.

**Tech Stack:** Flutter 3.44 / Dart 3.12 · Riverpod 2.6 · GoRouter · shared_preferences · existing widgets (`YourNumbersForm`, `StepperField`, `PlayerRosterRow`, `AppCard`) · ARB i18n (en + zh) · plain JS for the player web stepper.

**Spec:** [docs/superpowers/specs/2026-06-03-host-multi-entry-design.md](../specs/2026-06-03-host-multi-entry-design.md).

---

## File Structure

**Modified:**

| File | Change |
|---|---|
| `lib/services/room_repository.dart` | `submitPlayer` guard `<1`→`<0`; add `removePlayer`; delete `markAbsent`. |
| `lib/services/room_defaults.dart` | Add `hostName` get + `saveHostName`. |
| `lib/widgets/your_numbers_form.dart` | Stepper `min: 0`; net label uses `t.labelNet`. |
| `lib/widgets/player_roster_row.dart` | ⋯ menu Edit + **Remove** (drop Mark absent); add `isHost` badge. |
| `lib/screens/host_screen.dart` | Repeating Add-player card; roster shows all + host badge + prefill; wire Remove; drop host-as-special path + `_markAbsent`. |
| `lib/l10n/app_en.arb`, `lib/l10n/app_zh.arb` | New keys: `addPlayerTitle`, `buttonAddToRoster`, `menuRemove`, `badgeHost`, `labelNet`; reword `playersAppearAutomatically`. |
| `assets/web/player.js` | Stepper floor `Math.max(1…)`→`Math.max(0…)`. |

**Tests modified/added:**

| File | Covers |
|---|---|
| `test/room_repository_test.dart` | `submitPlayer` accepts 0; `removePlayer`; remove the markAbsent test. |
| `test/services/room_defaults_test.dart` | `hostName` round-trip. |
| `test/widgets/player_roster_row_test.dart` | Edit + Remove menu; Host badge. |
| `test/widgets/your_numbers_form_test.dart` | Buy-ins can step to 0. |
| `test/widgets/add_player_flow_test.dart` (new) | Submit appends a row + clears form; two adds → two rows. |

---

## Per-task quality gate

Every task ends with:

```bash
flutter analyze
# Expected: "No issues found!"
flutter test
# Expected: "All tests passed!"
```

0 errors / 0 warnings, fully green. Direct commits to `main` authorized.

---

## Task 1: Repo — allow 0 buy-ins, add removePlayer, drop markAbsent

**Files:**
- Modify: `lib/services/room_repository.dart`
- Modify: `test/room_repository_test.dart`

- [ ] **Step 1: Update tests**

In `test/room_repository_test.dart`: (a) find the existing `markAbsent` test and DELETE it; (b) add these tests (place near the other `submitPlayer` tests — adapt the room-creation helper to whatever the file already uses; most tests there create a room via `repo.createRoom(...)` then `repo.joinRoom(...)`):

```dart
test('submitPlayer accepts 0 buy-ins (gifted chips)', () async {
  final repo = RoomRepository(rng: Random(1));
  final code = await repo.createRoom(
    startingAmount: 1000,
    chipsPerUnit: 50,
    currencySymbol: CurrencySymbol.dollar,
  );
  await repo.joinRoom(code: code, name: 'Gift');
  await repo.submitPlayer(
    code: code, name: 'Gift', buyInCount: 0, remainingChips: 800);
  final sub = repo.snapshot(code)!.players.single.submission!;
  expect(sub.buyInCount, 0);
  expect(sub.remainingChips, 800);
});

test('submitPlayer still rejects negative buy-ins', () async {
  final repo = RoomRepository(rng: Random(1));
  final code = await repo.createRoom(
    startingAmount: 1000,
    chipsPerUnit: 50,
    currencySymbol: CurrencySymbol.dollar,
  );
  await repo.joinRoom(code: code, name: 'Neg');
  expect(
    () => repo.submitPlayer(
        code: code, name: 'Neg', buyInCount: -1, remainingChips: 0),
    throwsA(isA<RoomError>()),
  );
});

test('removePlayer drops the row', () async {
  final repo = RoomRepository(rng: Random(1));
  final code = await repo.createRoom(
    startingAmount: 1000,
    chipsPerUnit: 50,
    currencySymbol: CurrencySymbol.dollar,
  );
  await repo.joinRoom(code: code, name: 'Alice');
  await repo.joinRoom(code: code, name: 'Bob');
  await repo.removePlayer(code: code, name: 'Alice');
  expect(repo.snapshot(code)!.players.map((p) => p.name), <String>['Bob']);
});

test('removePlayer is a no-op for an unknown name', () async {
  final repo = RoomRepository(rng: Random(1));
  final code = await repo.createRoom(
    startingAmount: 1000,
    chipsPerUnit: 50,
    currencySymbol: CurrencySymbol.dollar,
  );
  await repo.joinRoom(code: code, name: 'Alice');
  await repo.removePlayer(code: code, name: 'Nobody'); // does not throw
  expect(repo.snapshot(code)!.players.single.name, 'Alice');
});
```

(If the test file doesn't already `import 'dart:math';`, add it.)

- [ ] **Step 2: Run to confirm fail**

```bash
flutter test test/room_repository_test.dart
# Expected: FAIL — removePlayer not defined; submitPlayer(0) currently throws
```

- [ ] **Step 3: Edit `lib/services/room_repository.dart`**

(a) In `submitPlayer`, change the guard:

```dart
    if (buyInCount < 0) {
      throw RoomError(RoomErrorCode.buyInCountInvalid, 'buy-in count must be ≥0');
    }
```

(b) Delete the entire `markAbsent` method.

(c) Add a `removePlayer` method (place it next to `submitPlayer`):

```dart
  Future<void> removePlayer({required String code, required String name}) async {
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomClosed, 'room is closed');
      }
      room.players.removeWhere((p) => p.name == name);
      await _store?.saveRoom(room);
    });
  }
```

- [ ] **Step 4: Run to confirm pass**

```bash
flutter test test/room_repository_test.dart
# Expected: All tests passed.
```

- [ ] **Step 5: Gate + commit**

```bash
flutter analyze && flutter test
# NOTE: this WILL fail flutter test until Task 5 removes the host_screen call
# to repo.markAbsent. If analyze flags `_markAbsent` referencing a deleted
# method, that's expected — proceed to commit the repo change only if analyze
# is otherwise clean of NEW issues. If host_screen.dart references markAbsent,
# temporarily keep markAbsent and remove it in Task 5 instead.
```

**Important sequencing note:** `lib/screens/host_screen.dart` currently calls `repo.markAbsent` in `_markAbsent`. Deleting the repo method now breaks compilation. To keep each task green, **defer deleting `markAbsent` to Task 5** (where its caller is also removed). In THIS task: do steps 1–4 (0-buy-in guard + `removePlayer` + tests) but DO NOT delete `markAbsent` yet. Commit:

```bash
git add lib/services/room_repository.dart test/room_repository_test.dart
git commit -m "feat(repo): allow 0 buy-ins + add removePlayer

submitPlayer's buyInCount<1 guard relaxes to <0 so a gifted-chips player
(0 buy-ins, positive remaining) is valid. New removePlayer drops a row
and persists via RoomStore. markAbsent removal deferred to the host-screen
task so the tree stays compiling.

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>"
```

---

## Task 2: RoomDefaults — remember host name

**Files:**
- Modify: `lib/services/room_defaults.dart`
- Modify: `test/services/room_defaults_test.dart`

- [ ] **Step 1: Add the failing test**

Append to `test/services/room_defaults_test.dart` (mirror the existing test's `SharedPreferences.setMockInitialValues({})` + `getInstance()` setup):

```dart
test('hostName round-trips and defaults to empty', () async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  final defaults = RoomDefaults(prefs);
  expect(defaults.hostName, '');
  await defaults.saveHostName('William');
  expect(RoomDefaults(prefs).hostName, 'William');
});
```

- [ ] **Step 2: Confirm fail**

```bash
flutter test test/services/room_defaults_test.dart
# Expected: FAIL — hostName / saveHostName not defined
```

- [ ] **Step 3: Edit `lib/services/room_defaults.dart`**

Add the key constant alongside the others:

```dart
  static const String _kHostName = 'colorup.defaults.hostName';
```

Add the getter (near the other getters):

```dart
  String get hostName => _prefs.getString(_kHostName) ?? '';
```

Add the setter (after `save`):

```dart
  Future<void> saveHostName(String name) async {
    await _prefs.setString(_kHostName, name);
  }
```

- [ ] **Step 4: Confirm pass + gate + commit**

```bash
flutter test test/services/room_defaults_test.dart
flutter analyze && flutter test
git add lib/services/room_defaults.dart test/services/room_defaults_test.dart
git commit -m "feat(prefs): remember host display name in RoomDefaults

hostName getter + saveHostName, defaulting to ''. Used to prefill the
Add-player form and badge the host's own roster row.

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>"
```

---

## Task 3: i18n — new ARB keys

**Files:**
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_zh.arb`

- [ ] **Step 1: Add keys to `lib/l10n/app_en.arb`**

```json
"addPlayerTitle": "Add player",
"buttonAddToRoster": "Add to roster",
"menuRemove": "Remove",
"badgeHost": "Host",
"labelNet": "Net"
```

And change the existing `playersAppearAutomatically` value to:

```json
"playersAppearAutomatically": "Add players above, or share the code so they can join.",
```

- [ ] **Step 2: Add to `lib/l10n/app_zh.arb`**

```json
"addPlayerTitle": "添加玩家",
"buttonAddToRoster": "加入名单",
"menuRemove": "移除",
"badgeHost": "主持",
"labelNet": "净盈亏"
```

And change `playersAppearAutomatically` to:

```json
"playersAppearAutomatically": "在上方添加玩家,或分享房间号让他们加入。",
```

- [ ] **Step 3: Regenerate + gate + commit**

```bash
flutter gen-l10n
flutter analyze && flutter test
git add lib/l10n/
git commit -m "i18n: Add-player + Remove + Host badge + Net strings (en/zh)

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>"
```

---

## Task 4: YourNumbersForm — buy-ins min 0 + neutral net label

**Files:**
- Modify: `lib/widgets/your_numbers_form.dart`
- Modify: `test/widgets/your_numbers_form_test.dart`

- [ ] **Step 1: Add the failing test**

Append to `test/widgets/your_numbers_form_test.dart` (reuse the file's existing pump helper / MaterialApp wrapper — it already pumps a `YourNumbersForm`):

```dart
testWidgets('buy-ins can step down to 0', (tester) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: YourNumbersForm(
        config: const RoomConfig(
          startingAmount: 1000,
          chipsPerUnit: 50,
          currencySymbol: CurrencySymbol.dollar,
        ),
        initialBuyIns: 1,
        onSubmit: (_, __, ___) {},
      ),
    ),
  ));
  await tester.tap(find.byKey(const Key('stepperMinus')));
  await tester.pump();
  expect(find.text('0'), findsOneWidget);
});
```

(Add any missing imports: `app_theme.dart`, `app_localizations.dart`, `room.dart`.)

- [ ] **Step 2: Confirm fail**

```bash
flutter test test/widgets/your_numbers_form_test.dart
# Expected: FAIL — stepper min is 1, can't reach 0
```

- [ ] **Step 3: Edit `lib/widgets/your_numbers_form.dart`**

Change the `StepperField` min from 1 to 0:

```dart
        StepperField(
          value: _buyIns,
          min: 0,
          max: 20,
          onChanged: (v) => setState(() => _buyIns = v),
        ),
```

And change the net label from `t.yourNet` to `t.labelNet`:

```dart
              Text(t.labelNet,
                  style: TextStyle(color: palette.muted, fontSize: 12)),
```

- [ ] **Step 4: Confirm pass + gate + commit**

```bash
flutter test test/widgets/your_numbers_form_test.dart
flutter analyze && flutter test
git add lib/widgets/your_numbers_form.dart test/widgets/your_numbers_form_test.dart
git commit -m "feat(form): YourNumbersForm allows 0 buy-ins + neutral Net label

Stepper min 1→0 (gifted-chips player). Net label uses t.labelNet ('Net')
instead of t.yourNet — the form is shared by the host's own entry, the
edit-guest sheet, and now the generic Add-player card.

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>"
```

---

## Task 5: PlayerRosterRow — Edit + Remove menu, Host badge

**Files:**
- Modify: `lib/widgets/player_roster_row.dart`
- Modify: `test/widgets/player_roster_row_test.dart`

- [ ] **Step 1: Update the test**

In `test/widgets/player_roster_row_test.dart`: the existing test passes `onAbsent:` and checks for the Mark-absent menu item. Replace `onAbsent` with `onRemove`, and update the menu assertion to expect "Remove" instead of "Mark absent". Add a Host-badge test. The full test body becomes (adapt the existing helper for building a submitted `Player`):

```dart
testWidgets('submitted row shows signed net and Edit/Remove menu', (tester) async {
  String? action;
  final player = Player(
    name: 'Jake',
    joinedAt: DateTime.utc(2026, 5, 30),
    submission: PlayerSubmission(
        buyInCount: 1, remainingChips: 500, submittedAt: DateTime.utc(2026, 5, 30)),
  );
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: PlayerRosterRow(
        player: player,
        config: const RoomConfig(
          startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar),
        isHost: false,
        onEdit: () => action = 'edit',
        onRemove: () => action = 'remove',
      ),
    ),
  ));
  expect(find.text('Jake'), findsOneWidget);
  expect(find.text(r'-$10.00'), findsOneWidget);
  await tester.tap(find.byKey(const Key('rowMenu')));
  await tester.pumpAndSettle();
  expect(find.text('Edit numbers'), findsOneWidget);
  expect(find.text('Remove'), findsOneWidget);
  expect(find.text('Mark absent'), findsNothing);
  await tester.tap(find.text('Remove'));
  await tester.pumpAndSettle();
  expect(action, 'remove');
});

testWidgets('host row shows the Host badge', (tester) async {
  final player = Player(name: 'William', joinedAt: DateTime.utc(2026, 5, 30));
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: PlayerRosterRow(
        player: player,
        config: const RoomConfig(
          startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar),
        isHost: true,
        onEdit: () {},
        onRemove: () {},
      ),
    ),
  ));
  expect(find.text('Host'), findsOneWidget);
});
```

- [ ] **Step 2: Confirm fail**

```bash
flutter test test/widgets/player_roster_row_test.dart
# Expected: FAIL — onRemove / isHost not defined
```

- [ ] **Step 3: Edit `lib/widgets/player_roster_row.dart`**

(a) Replace the `onAbsent` field with `onRemove`, add `isHost`:

```dart
  final Player player;
  final RoomConfig config;
  final bool isHost;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  const PlayerRosterRow({
    super.key,
    required this.player,
    required this.config,
    required this.onEdit,
    required this.onRemove,
    this.isHost = false,
  });
```

(b) Render the Host badge next to the name. Replace the name `Text(...)` with a Row:

```dart
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        player.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: absent ? palette.muted : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (isHost) ...<Widget>[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(
                            theme.colorScheme.primary.withValues(alpha: 0.12),
                            theme.colorScheme.surface,
                          ),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          t.badgeHost.toUpperCase(),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
```

(c) Update the ⋯ menu: rename the `absent` branch to `remove`, drop the `if (!absent)` gate:

```dart
            onSelected: (v) {
              if (v == 'edit') onEdit();
              if (v == 'remove') onRemove();
            },
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'edit',
                child: Text(t.menuEditNumbers),
              ),
              PopupMenuItem<String>(
                value: 'remove',
                child: Text(t.menuRemove),
              ),
            ],
```

(d) Update the doc comment to "Edit numbers / Remove".

- [ ] **Step 4: Confirm pass + gate + commit**

```bash
flutter test test/widgets/player_roster_row_test.dart
flutter analyze
# (full `flutter test` may still fail until Task 6 updates host_screen's call
#  site — host_screen passes onAbsent: which no longer exists. That's expected;
#  Task 6 fixes the caller. Commit this widget change now.)
git add lib/widgets/player_roster_row.dart test/widgets/player_roster_row_test.dart
git commit -m "feat(widget): PlayerRosterRow — Edit + Remove menu, Host badge

⋯ menu drops Mark absent for Remove. New isHost flag renders a small
accent 'HOST' badge next to the name. host_screen call site updated in
the next task.

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>"
```

---

## Task 6: Host screen — repeating Add-player card, roster-shows-all, badge, remove

**Files:**
- Modify: `lib/screens/host_screen.dart`
- Modify: `lib/services/room_repository.dart` (finally delete `markAbsent` here)
- Create: `test/widgets/add_player_flow_test.dart`

This is the integration task. Read `lib/screens/host_screen.dart` fully first.

### Behavior to implement

1. **Add-player card** replaces the "Your numbers" card. It is ALWAYS the form (never the `_MySummary` collapse). Build it with `YourNumbersForm`:
   - `initialName`: the prefill — `_addNamePrefill()` (see below).
   - `nameLocked: false` (always editable).
   - `initialBuyIns: 1`, `initialChips: null`.
   - `config: room.config`.
   - `softMaxChips: room.config.startingAmount * 50` (same anti-troll cap the web uses).
   - `submitLabel: t.buttonAddToRoster`.
   - `errorText: _addError`.
   - `onSubmit: _addPlayer`.
   - Title label above it: `t.addPlayerTitle` (reuse the existing accent label style currently wrapping `t.yourNumbersTitle`).
   - Wrap the form in a `KeyedSubtree(key: ValueKey(_addFormGen), child: …)` so incrementing `_addFormGen` after a successful add rebuilds it fresh (clears name/chips, buy-ins back to 1). This is the "clear + keep open" mechanism.

2. **State fields** — replace `_myName`, `_editingMyCard`, `_myCardError` with:
   ```dart
   String? _addError;
   int _addFormGen = 0;
   ```
   Delete `_MySummary`, `_mySubmission`, and the `_editingMyCard ? … : _MySummary(…)` ternary.

3. **`_addPlayer`** (replaces `_submitMyCard`):
   ```dart
   Future<void> _addPlayer(String name, int buyIns, int chips) async {
     final String? code = ref.read(hostSessionProvider).code;
     if (code == null) return;
     final AppLocalizations t = AppLocalizations.of(context);
     final RoomDefaults defaults = ref.read(roomDefaultsProvider);
     try {
       final RoomRepository repo = ref.read(roomRepositoryProvider);
       await repo.joinRoom(code: code, name: name);
       await repo.submitPlayer(
         code: code, name: name, buyInCount: buyIns, remainingChips: chips);
       // Bootstrap: the first player the host adds in a fresh install is taken
       // to be the host. Remember their name for the badge + future prefills.
       if (defaults.hostName.isEmpty) {
         await defaults.saveHostName(name);
       }
       if (!mounted) return;
       setState(() {
         _addError = null;
         _addFormGen += 1; // rebuild the form empty, keep it open
       });
       ref.read(hostSessionProvider.notifier).bump();
     } on RoomError catch (e) {
       if (!mounted) return;
       setState(() => _addError = _localizedRoomError(t, e));
     }
   }
   ```

4. **Prefill helper**:
   ```dart
   String? _addNamePrefill(Room room) {
     final String hostName = ref.read(roomDefaultsProvider).hostName;
     if (hostName.isEmpty) return null;
     final bool alreadyIn = room.players.any((p) => p.name == hostName);
     return alreadyIn ? null : hostName;
   }
   ```

5. **Roster shows all** — change the two view-helper calls to pass `hostName: null`:
   ```dart
   final List<Player> roster = rosterForDisplay(room, hostName: null);
   final SubmissionProgress prog = submissionProgress(room, hostName: null);
   ```

6. **Host badge + Remove wiring** — in the roster `PlayerRosterRow`:
   ```dart
   final String hostName = ref.read(roomDefaultsProvider).hostName;
   …
   PlayerRosterRow(
     player: roster[i],
     config: room.config,
     isHost: hostName.isNotEmpty && roster[i].name == hostName,
     onEdit: () => _editGuest(roster[i].name),
     onRemove: () => _removePlayer(roster[i].name),
   ),
   ```

7. **`_removePlayer`** (replaces `_markAbsent`):
   ```dart
   Future<void> _removePlayer(String name) async {
     final String? code = ref.read(hostSessionProvider).code;
     if (code == null) return;
     await ref.read(roomRepositoryProvider).removePlayer(code: code, name: name);
     ref.read(hostSessionProvider.notifier).bump();
   }
   ```

8. **Edit-guest sheet** — unchanged behavior, but it still constructs `YourNumbersForm` with `nameLocked: true` (keep). It's fine.

9. **Delete `markAbsent`** from `lib/services/room_repository.dart` now (its only caller `_markAbsent` is gone). This makes the tree compile cleanly with Task 5's PlayerRosterRow.

10. **Imports** — add `room_defaults` provider usage (`roomDefaultsProvider` is already in `app_providers.dart`; confirm the import). Remove now-unused imports if any.

- [ ] **Step 1: Write the new flow test**

Create `test/widgets/add_player_flow_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/your_numbers_form.dart';

// Drives YourNumbersForm the way the host Add-player card does: submit appends
// a player, the parent clears the form. This is a focused integration of the
// form + repo, not the full HostScreen (which needs an embedded server).
void main() {
  testWidgets('two adds create two players via the repo', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar);

    int gen = 0;
    Future<void> add(String name, int buyIns, int chips) async {
      await repo.joinRoom(code: code, name: name);
      await repo.submitPlayer(
          code: code, name: name, buyInCount: buyIns, remainingChips: chips);
      gen += 1;
    }

    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(builder: (ctx, setState) {
            return KeyedSubtree(
              key: ValueKey<int>(gen),
              child: YourNumbersForm(
                config: const RoomConfig(
                  startingAmount: 1000, chipsPerUnit: 50,
                  currencySymbol: CurrencySymbol.dollar),
                submitLabel: 'Add to roster',
                onSubmit: (n, b, c) async {
                  await add(n, b, c);
                  setState(() {});
                },
              ),
            );
          }),
        ),
      ),
    ));

    await tester.enterText(find.byKey(const Key('ynName')), 'Alice');
    await tester.enterText(find.byKey(const Key('ynChips')), '1500');
    await tester.tap(find.byKey(const Key('ynSubmit')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('ynName')), 'Bob');
    await tester.enterText(find.byKey(const Key('ynChips')), '500');
    await tester.tap(find.byKey(const Key('ynSubmit')));
    await tester.pumpAndSettle();

    expect(repo.snapshot(code)!.players.map((p) => p.name), <String>['Alice', 'Bob']);
  });
}
```

- [ ] **Step 2: Confirm fail (form/flow may already pass; host_screen edits drive the real change)**

```bash
flutter test test/widgets/add_player_flow_test.dart
# This test mostly exercises the form+repo contract. If it passes immediately,
# good — it pins the "clear-and-readd" contract. Proceed to the host edits.
```

- [ ] **Step 3: Implement the host-screen changes (items 1–10 above) + delete `markAbsent`**

Make all edits described in "Behavior to implement". Keep the QR hero, reconciliation line, progress bar, settle bar, and edit-guest sheet untouched except the two `hostName: null` swaps and the roster row params.

- [ ] **Step 4: Run the full suite**

```bash
flutter analyze
# Expected: 0/0 (no references to _myName/_editingMyCard/_MySummary/markAbsent)
flutter test
# Expected: All tests passed. (host screen has no widget test today; the flow
# test + repo/form tests cover the logic.)
```

If any existing test referenced the old host card behavior, fix it in place.

- [ ] **Step 5: Commit**

```bash
git add lib/screens/host_screen.dart lib/services/room_repository.dart test/widgets/add_player_flow_test.dart
git commit -m "feat(host): repeating Add-player card; roster shows all + Host badge + Remove

The Your-numbers card becomes an always-open Add-player form: each submit
joins+submits a player, then the form rebuilds empty (KeyedSubtree gen
bump) and stays open — unlimited entries. Host is just another roster row,
badged when its name matches the remembered host name (saved on first add,
prefilled until the host has added themselves). Roster + progress now count
all players (hostName: null). Row ⋯ menu Remove calls repo.removePlayer.
Deletes the old host-as-special path (_myName/_editingMyCard/_MySummary)
and the now-unused RoomRepository.markAbsent.

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>"
```

---

## Task 7: Player web — allow 0 buy-ins

**Files:**
- Modify: `assets/web/player.js`

- [ ] **Step 1: Edit `setBuy` in `assets/web/player.js`**

Change the clamp floor from 1 to 0:

```js
    function setBuy(n) {
      buyIns = Math.max(0, Math.min(20, n));
      bValue.textContent = String(buyIns);
      bMinus.disabled = buyIns <= 0;
      bPlus.disabled = buyIns >= 20;
      refreshNet();
    }
```

(Only the `Math.max(0, …)` and `bMinus.disabled = buyIns <= 0` lines change.)

- [ ] **Step 2: Gate**

```bash
flutter analyze && flutter test
# Expected: clean + green. (http_handlers_test serves player.js as a static
# asset; if any test asserts the old min, update it.)
```

- [ ] **Step 3: Commit**

```bash
git add assets/web/player.js
git commit -m "feat(web): player buy-ins stepper allows 0 (gifted chips)

Mirrors the host form — a web player who was gifted chips and never bought
in can report 0 buy-ins. setBuy floor 1→0.

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>"
```

---

## Task 8: Final gate + manual smoke

- [ ] **Step 1: Full gate**

```bash
flutter analyze   # 0/0
flutter test      # all green, count up from Spec A's 130
```

- [ ] **Step 2: Tell the user it's ready for Xcode**

Manual smoke test:
1. Create a room. The Add-player card shows, name prefilled with remembered host name (or empty on first-ever install).
2. Enter your own name + buy-ins + chips → **Add to roster** → you appear in the roster with a **Host** badge; the form clears and stays open.
3. Add a second player (e.g. a friend who left) → appears as a second row; form clears again. Repeat a third — confirm no limit.
4. Set a player's buy-ins to **0** with positive chips → net shows pure positive; settles without a conservation error if the numbers balance.
5. ⋯ on a row → **Edit numbers** works; **Remove** deletes the row (no "Mark absent").
6. Have someone scan the QR and join from a browser → they appear in the same roster alongside host-added players.
7. Add a duplicate name → inline "name taken" error, form keeps your values.
8. Settle with ≥2 active players → result screen unchanged.
9. Background + kill the app mid-entry → reopen → Resume banner → room with all host-added players intact (Spec A persistence).

- [ ] **Step 3: Final commit if anything changed during integration**

```bash
git status   # if clean, skip
```

---

## Self-Review (run before publishing)

**Spec coverage:**

| Spec section | Task |
|---|---|
| Repeating Add-player form | 4 (form), 6 (host wiring) |
| Host is just another roster row | 6 |
| Host name badge + prefill + remembered pref | 2, 5, 6 |
| Edit + Remove menu; removePlayer | 1, 5, 6 |
| Drop Mark absent UI + repo method; keep field | 1 (defer), 5, 6 |
| Roster shows all | 6 |
| 0 buy-ins (repo + host stepper + web stepper) | 1, 4, 7 |
| i18n | 3 |

**Placeholder scan:** none — every step has concrete code or a precise behavior list.

**Type consistency:** `removePlayer({code, name})`, `PlayerRosterRow(isHost, onRemove)`, `RoomDefaults.hostName`/`saveHostName`, `_addPlayer`/`_removePlayer`/`_addNamePrefill`/`_addFormGen`/`_addError` are used consistently across tasks. `markAbsent` deletion is deferred to Task 6 so the tree compiles after every task.

---

## Execution Handoff

Per CLAUDE.md, default execution is **subagent-driven-development**. Plan complete.
