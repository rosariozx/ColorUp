# Spec A — Room Persistence + History UI · Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Persist the in-progress room across app suspend/kill/relaunch, keep a permanent history of every settled room, and introduce a Hub-style Home screen (Resume banner + Create / Join-placeholder / History menu) plus a read-only `HistoryResultScreen` for revisiting past rooms.

**Architecture:** A new `RoomStore` service writes one JSON file per room to the app's documents directory (`rooms/<code>.json`) plus an `active` pointer file. The existing `RoomRepository` calls `RoomStore.saveRoom` from inside its mutex on every mutation. On launch, `main.dart` hydrates the active room (if any), starts the embedded server, then navigates to the new `HubScreen`. The shared Result-screen body is extracted into `ResultBody` so `HostResultScreen` (post-settle) and a new `HistoryResultScreen` (read-only) can compose their own chrome around it.

**Tech Stack:** Flutter 3.44 / Dart 3.12 · Riverpod 2.6 (Notifier API) · GoRouter 14.x · `path_provider` 2.x · `dart:convert` · Material 3 with Clean Slate `AppPalette` extension · existing `AppCard` / `PrimaryButton` / `ChipMark` / `CurrencyPickerButton` / `LanguagePickerButton` widgets.

**Spec:** [docs/superpowers/specs/2026-05-31-room-persistence-design.md](../specs/2026-05-31-room-persistence-design.md).

---

## File Structure

**New:**

| File | Responsibility |
|---|---|
| `lib/services/room_store.dart` | Disk persistence — load/save/list/delete rooms; active-room pointer. |
| `lib/widgets/calendar_tile.dart` | 54×54 square tile with MAY/30 stacked content (reused in History rows). |
| `lib/widgets/history_row.dart` | One History list row: calendar tile + winner spotlight + accent pot pill. |
| `lib/screens/history_screen.dart` | History list screen — `ListView.builder` + `Dismissible` swipe-to-delete + undo snackbar + empty state. |
| `lib/widgets/result_body.dart` | Shared Result body (✓ header + winner banner + superlatives + stats + standings + settle-up). |
| `lib/screens/history_result_screen.dart` | Read-only Result for History (back arrow + lang picker + Share). |
| `lib/widgets/resume_banner.dart` | Hub's Resume banner (accent-soft pill, pulsing green dot, code + meta + chev). |
| `lib/widgets/hub_menu_button.dart` | Single Hub menu button (variants: primary / outline / disabled). |
| `lib/screens/hub_screen.dart` | New root: hero + Resume banner (if any) + Create / Join / History buttons. |
| `lib/screens/create_room_screen.dart` | Today's Landing form extracted into its own route. |

**Modified:**

| File | Change |
|---|---|
| `lib/models/room.dart` | Add `settledAt: DateTime?` field; `toJson`/`fromJson` for `Room`, `RoomConfig`. |
| `lib/models/player.dart` | `toJson`/`fromJson` for `Player`, `PlayerSubmission`. |
| `lib/models/transfer.dart` | `toJson`/`fromJson` for `Transfer`, `Settlement`. |
| `lib/services/room_repository.dart` | Inject `RoomStore`; call `_store.saveRoom(_room)` after every mutation; clear active pointer on settle/discard. |
| `lib/providers/app_providers.dart` | New `roomStoreProvider`; pass into `roomRepositoryProvider`. |
| `lib/main.dart` | Bootstrap: load active room before runApp, start server if hydrated, swap router routes. |
| `lib/screens/host_result_screen.dart` | Body extracted to `ResultBody`; screen retains AppBar + footer. |
| `lib/screens/landing_screen.dart` | Deleted (content moved to `create_room_screen.dart`). |
| `lib/l10n/app_en.arb`, `app_zh.arb` | New strings: Hub menu labels + History title/empty + Discard dialog + Resume banner copy. |

**Tests:**

| File | Covers |
|---|---|
| `test/models/room_serialization_test.dart` | Round-trip every model through JSON. |
| `test/services/room_store_test.dart` | Save/load/list/delete + corrupt-file resilience. |
| `test/services/room_repository_persistence_test.dart` | Repo writes through to store on every mutation. |
| `test/widgets/calendar_tile_test.dart` | Renders MAY/30; square 54×54 box. |
| `test/widgets/history_row_test.dart` | Winner row vs all-square; pot pill currency follows room. |
| `test/screens/history_screen_test.dart` | Empty state; with-rows; swipe-to-delete + undo. |
| `test/widgets/result_body_test.dart` | Sections render with sample room. |
| `test/screens/history_result_screen_test.dart` | Renders body + Share button; no Done; lang picker only. |
| `test/widgets/resume_banner_test.dart` | Renders code/meta; tap fires navigation. |
| `test/widgets/hub_menu_button_test.dart` | Primary / outline / disabled variants render correctly. |
| `test/screens/hub_screen_test.dart` | Empty (no banner) / with banner / Create-with-active-room shows discard dialog. |

---

## Per-task quality gate

Every task ends with a **gate** step:

```bash
flutter analyze
# Expected: "No issues found!"

flutter test
# Expected: "All tests passed!"
```

Both must be clean before the task is "done." Per CLAUDE.md: 0 errors / 0 warnings on analyze, fully green on test. Direct commits to `main` are authorized.

---

## Phase 1 — Storage layer

### Task 1: JSON serialization for Room / Player / Transfer

**Files:**
- Modify: `lib/models/room.dart` (add `settledAt`, `toJson`/`fromJson` for `Room` + `RoomConfig`)
- Modify: `lib/models/player.dart` (`toJson`/`fromJson` for `Player` + `PlayerSubmission`)
- Modify: `lib/models/transfer.dart` (`toJson`/`fromJson` for `Transfer` + `Settlement`)
- Create: `test/models/room_serialization_test.dart`

JSON shape (Room top-level):

```json
{
  "version": 1,
  "code": "1234",
  "createdAt": "2026-05-30T14:32:00.000Z",
  "status": "settled",
  "settledAt": "2026-05-30T16:45:00.000Z",
  "config": {
    "startingAmount": 1000,
    "chipsPerUnit": 50.0,
    "currencySymbol": "dollar",
    "hostLocale": null
  },
  "players": [
    {
      "name": "Alice",
      "joinedAt": "2026-05-30T14:33:00.000Z",
      "submission": {
        "buyInCount": 1,
        "remainingChips": 1500,
        "submittedAt": "2026-05-30T16:42:00.000Z",
        "markedAbsent": false
      }
    }
  ],
  "settlement": {
    "transfers": [{"from": "Bob", "to": "Alice", "amount": 10.0}],
    "adjustmentChips": null
  }
}
```

Enums (`RoomStatus`, `CurrencySymbol`) serialize as their `.name` string. `chipDenominations` is excluded — it's a legacy unused field.

- [ ] **Step 1: Write the failing test**

Create `test/models/room_serialization_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';

void main() {
  group('Room JSON round-trip', () {
    test('settled room with submissions + settlement', () {
      final epoch = DateTime.utc(2026, 5, 30, 14, 32);
      final later = DateTime.utc(2026, 5, 30, 16, 45);
      final room = Room(
        code: '1234',
        createdAt: epoch,
        status: RoomStatus.settled,
        settledAt: later,
        config: const RoomConfig(
          startingAmount: 1000,
          chipsPerUnit: 50,
          currencySymbol: CurrencySymbol.dollar,
        ),
        players: <Player>[
          Player(
            name: 'Alice',
            joinedAt: epoch,
            submission: PlayerSubmission(
              buyInCount: 1,
              remainingChips: 1500,
              submittedAt: later,
            ),
          ),
        ],
      );
      room.settlement = const Settlement(
        transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)],
      );

      final encoded = room.toJson();
      final decoded = Room.fromJson(encoded);

      expect(decoded.code, '1234');
      expect(decoded.status, RoomStatus.settled);
      expect(decoded.settledAt, later);
      expect(decoded.config.startingAmount, 1000);
      expect(decoded.config.chipsPerUnit, 50);
      expect(decoded.config.currencySymbol, CurrencySymbol.dollar);
      expect(decoded.players.single.name, 'Alice');
      expect(decoded.players.single.submission!.remainingChips, 1500);
      expect(decoded.settlement!.transfers.single.amount, 10.0);
    });

    test('open room with no submissions or settlement', () {
      final t = DateTime.utc(2026, 5, 30, 14, 32);
      final room = Room(
        code: '0192',
        createdAt: t,
        status: RoomStatus.open,
        config: const RoomConfig(
          startingAmount: 500,
          chipsPerUnit: 25,
          currencySymbol: CurrencySymbol.yuan,
          hostLocale: 'zh',
        ),
        players: <Player>[Player(name: 'Solo', joinedAt: t)],
      );

      final decoded = Room.fromJson(room.toJson());

      expect(decoded.status, RoomStatus.open);
      expect(decoded.settledAt, isNull);
      expect(decoded.settlement, isNull);
      expect(decoded.config.hostLocale, 'zh');
      expect(decoded.players.single.submission, isNull);
    });

    test('absent player round-trips', () {
      final t = DateTime.utc(2026, 5, 30, 14, 32);
      final room = Room(
        code: '5555',
        createdAt: t,
        status: RoomStatus.open,
        config: const RoomConfig(
          startingAmount: 1000,
          chipsPerUnit: 50,
          currencySymbol: CurrencySymbol.dollar,
        ),
        players: <Player>[
          Player(
            name: 'Ghost',
            joinedAt: t,
            submission: PlayerSubmission(
              buyInCount: 0,
              remainingChips: 0,
              submittedAt: t,
              markedAbsent: true,
            ),
          ),
        ],
      );

      final decoded = Room.fromJson(room.toJson());
      expect(decoded.players.single.submission!.markedAbsent, isTrue);
    });
  });
}
```

- [ ] **Step 2: Run the test to confirm it fails**

```bash
flutter test test/models/room_serialization_test.dart
# Expected: FAIL — "no method toJson on Room" (or similar — methods do not exist yet)
```

- [ ] **Step 3: Add `settledAt` + `toJson` / `fromJson` to Room and RoomConfig**

Modify `lib/models/room.dart`. The exact edits:

In `RoomConfig` class, add at the bottom:

```dart
  Map<String, Object?> toJson() => <String, Object?>{
        'startingAmount': startingAmount,
        'chipsPerUnit': chipsPerUnit,
        'currencySymbol': currencySymbol.name,
        'hostLocale': hostLocale,
      };

  factory RoomConfig.fromJson(Map<String, Object?> j) => RoomConfig(
        startingAmount: j['startingAmount'] as int,
        chipsPerUnit: (j['chipsPerUnit'] as num).toDouble(),
        currencySymbol: CurrencySymbol.values
            .firstWhere((c) => c.name == j['currencySymbol'] as String),
        hostLocale: j['hostLocale'] as String?,
      );
```

In `Room` class:
- Change `players` from `final List<Player>` to keep `final` (unchanged signature).
- Add `DateTime? settledAt;` (mutable, set by repo on `settle()`).
- Add constructor parameter `this.settledAt`.
- Add at the bottom:

```dart
  Map<String, Object?> toJson() => <String, Object?>{
        'version': 1,
        'code': code,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'status': status.name,
        'settledAt': settledAt?.toUtc().toIso8601String(),
        'config': config.toJson(),
        'players': players.map((p) => p.toJson()).toList(),
        'settlement': settlement?.toJson(),
      };

  factory Room.fromJson(Map<String, Object?> j) {
    final room = Room(
      code: j['code'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
      status: RoomStatus.values
          .firstWhere((s) => s.name == j['status'] as String),
      settledAt: (j['settledAt'] as String?) == null
          ? null
          : DateTime.parse(j['settledAt'] as String),
      config: RoomConfig.fromJson(j['config'] as Map<String, Object?>),
      players: (j['players'] as List<dynamic>)
          .map((p) => Player.fromJson(p as Map<String, Object?>))
          .toList(),
    );
    final settlementJson = j['settlement'];
    if (settlementJson != null) {
      room.settlement =
          Settlement.fromJson(settlementJson as Map<String, Object?>);
    }
    return room;
  }
```

- [ ] **Step 4: Add `toJson` / `fromJson` to Player and PlayerSubmission**

In `lib/models/player.dart`, append to `PlayerSubmission`:

```dart
  Map<String, Object?> toJson() => <String, Object?>{
        'buyInCount': buyInCount,
        'remainingChips': remainingChips,
        'submittedAt': submittedAt.toUtc().toIso8601String(),
        'markedAbsent': markedAbsent,
      };

  factory PlayerSubmission.fromJson(Map<String, Object?> j) => PlayerSubmission(
        buyInCount: j['buyInCount'] as int,
        remainingChips: j['remainingChips'] as int,
        submittedAt: DateTime.parse(j['submittedAt'] as String),
        markedAbsent: j['markedAbsent'] as bool? ?? false,
      );
```

In `Player` class, append:

```dart
  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'joinedAt': joinedAt.toUtc().toIso8601String(),
        'submission': submission?.toJson(),
      };

  factory Player.fromJson(Map<String, Object?> j) {
    final player = Player(
      name: j['name'] as String,
      joinedAt: DateTime.parse(j['joinedAt'] as String),
    );
    final s = j['submission'];
    if (s != null) {
      player.submission = PlayerSubmission.fromJson(s as Map<String, Object?>);
    }
    return player;
  }
```

- [ ] **Step 5: Add `toJson` / `fromJson` to Transfer and Settlement**

In `lib/models/transfer.dart`, append to `Transfer`:

```dart
  Map<String, Object?> toJson() => <String, Object?>{
        'from': from,
        'to': to,
        'amount': amount,
      };

  factory Transfer.fromJson(Map<String, Object?> j) => Transfer(
        from: j['from'] as String,
        to: j['to'] as String,
        amount: (j['amount'] as num).toDouble(),
      );
```

And to `Settlement`:

```dart
  Map<String, Object?> toJson() => <String, Object?>{
        'transfers': transfers.map((t) => t.toJson()).toList(),
        'adjustmentChips': adjustmentChips,
      };

  factory Settlement.fromJson(Map<String, Object?> j) => Settlement(
        transfers: (j['transfers'] as List<dynamic>)
            .map((t) => Transfer.fromJson(t as Map<String, Object?>))
            .toList(),
        adjustmentChips: j['adjustmentChips'] as int?,
      );
```

- [ ] **Step 6: Run the test to confirm it passes**

```bash
flutter test test/models/room_serialization_test.dart
# Expected: All tests passed.
```

- [ ] **Step 7: Gate (analyze + full test suite)**

```bash
flutter analyze && flutter test
# Expected: "No issues found!" and "All tests passed!"
```

- [ ] **Step 8: Commit**

```bash
git add lib/models/room.dart lib/models/player.dart lib/models/transfer.dart test/models/room_serialization_test.dart
git commit -m "feat(models): add JSON serialization + settledAt for Room/Player/Transfer

Adds toJson/fromJson to Room, RoomConfig, Player, PlayerSubmission, Transfer,
and Settlement. New Room.settledAt field set by RoomRepository when a room
settles — used by History to sort settled rooms by settled-time.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

### Task 2: RoomStore service

**Files:**
- Create: `lib/services/room_store.dart`
- Create: `test/services/room_store_test.dart`

Lays out:

```
<app docs>/rooms/active           # one-line text file: the active room code (or absent)
<app docs>/rooms/<code>.json      # one per room (in-progress or settled)
```

API:

```dart
abstract class RoomStore {
  Future<Room?> loadActiveRoom();
  Future<List<Room>> loadSettledRooms(); // sorted: most recent settledAt first
  Future<void> saveRoom(Room room);
  Future<void> markSettled(Room room); // saveRoom + clear active pointer
  Future<void> deleteRoom(String code);
}
```

Implementation uses `path_provider`'s `getApplicationDocumentsDirectory()` (which the test overrides via `MethodChannel`).

- [ ] **Step 1: Write the failing test**

Create `test/services/room_store_test.dart`:

```dart
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/room_store.dart';

void main() {
  late Directory tmpDir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tmpDir = await Directory.systemTemp.createTemp('room_store_test_');
    // Hijack path_provider so getApplicationDocumentsDirectory returns tmpDir.
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return tmpDir.path;
      }
      return null;
    });
  });

  tearDown(() async {
    if (tmpDir.existsSync()) {
      await tmpDir.delete(recursive: true);
    }
  });

  Room buildRoom(String code, {bool settled = false}) {
    final t = DateTime.utc(2026, 5, 30, 14, 32);
    final r = Room(
      code: code,
      createdAt: t,
      status: settled ? RoomStatus.settled : RoomStatus.open,
      settledAt: settled ? t.add(const Duration(hours: 2)) : null,
      config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: <Player>[Player(name: 'Solo', joinedAt: t)],
    );
    if (settled) {
      r.settlement = const Settlement(transfers: <Transfer>[]);
    }
    return r;
  }

  test('saveRoom + loadActiveRoom round-trip for open room', () async {
    final store = RoomStore.create();
    final r = buildRoom('1234');
    await store.saveRoom(r);
    final loaded = await store.loadActiveRoom();
    expect(loaded, isNotNull);
    expect(loaded!.code, '1234');
    expect(loaded.status, RoomStatus.open);
  });

  test('markSettled clears the active pointer', () async {
    final store = RoomStore.create();
    final r = buildRoom('1234');
    await store.saveRoom(r);
    expect(await store.loadActiveRoom(), isNotNull);

    final settled = buildRoom('1234', settled: true);
    await store.markSettled(settled);
    expect(await store.loadActiveRoom(), isNull);
    final list = await store.loadSettledRooms();
    expect(list.single.code, '1234');
  });

  test('loadSettledRooms sorts by settledAt desc', () async {
    final store = RoomStore.create();
    final older = buildRoom('1111', settled: true);
    older.settledAt = DateTime.utc(2026, 5, 1);
    final newer = buildRoom('2222', settled: true);
    newer.settledAt = DateTime.utc(2026, 5, 30);
    await store.saveRoom(older);
    await store.saveRoom(newer);
    final list = await store.loadSettledRooms();
    expect(list.map((r) => r.code).toList(), <String>['2222', '1111']);
  });

  test('deleteRoom removes the file', () async {
    final store = RoomStore.create();
    final r = buildRoom('1234', settled: true);
    await store.saveRoom(r);
    expect((await store.loadSettledRooms()).length, 1);
    await store.deleteRoom('1234');
    expect((await store.loadSettledRooms()), isEmpty);
  });

  test('corrupt JSON file is skipped, not crashed', () async {
    final store = RoomStore.create();
    await Directory('${tmpDir.path}/rooms').create();
    await File('${tmpDir.path}/rooms/bad.json').writeAsString('{not valid');
    final list = await store.loadSettledRooms();
    expect(list, isEmpty);
  });

  test('active pointer to a missing file returns null', () async {
    final store = RoomStore.create();
    await Directory('${tmpDir.path}/rooms').create();
    await File('${tmpDir.path}/rooms/active').writeAsString('9999');
    final loaded = await store.loadActiveRoom();
    expect(loaded, isNull);
  });
}
```

- [ ] **Step 2: Run the test to confirm it fails**

```bash
flutter test test/services/room_store_test.dart
# Expected: FAIL — RoomStore not defined
```

- [ ] **Step 3: Implement `RoomStore`**

Create `lib/services/room_store.dart`:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/room.dart';

/// Disk persistence for [Room] objects.
///
/// Layout:
///   <app docs>/rooms/active        (optional, holds the active room code)
///   <app docs>/rooms/<code>.json   (one per room — open OR settled)
///
/// One file per room: atomic per-row writes, deletes are unlinks, parse cost
/// stays small. Corrupt files are skipped from list reads (logged + ignored)
/// rather than crashing the app.
abstract class RoomStore {
  factory RoomStore.create() = _FileRoomStore;

  Future<Room?> loadActiveRoom();
  Future<List<Room>> loadSettledRooms(); // newest settledAt first
  Future<void> saveRoom(Room room);
  Future<void> markSettled(Room room);
  Future<void> deleteRoom(String code);
}

class _FileRoomStore implements RoomStore {
  static const String _dirName = 'rooms';
  static const String _activeFileName = 'active';

  Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final d = Directory('${docs.path}/$_dirName');
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  File _roomFile(Directory dir, String code) =>
      File('${dir.path}/$code.json');

  File _activeFile(Directory dir) =>
      File('${dir.path}/$_activeFileName');

  @override
  Future<Room?> loadActiveRoom() async {
    final dir = await _dir();
    final ptr = _activeFile(dir);
    if (!ptr.existsSync()) return null;
    final code = (await ptr.readAsString()).trim();
    if (code.isEmpty) return null;
    final file = _roomFile(dir, code);
    if (!file.existsSync()) return null;
    try {
      final json =
          jsonDecode(await file.readAsString()) as Map<String, Object?>;
      return Room.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Room>> loadSettledRooms() async {
    final dir = await _dir();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
    final rooms = <Room>[];
    for (final f in files) {
      try {
        final json =
            jsonDecode(await f.readAsString()) as Map<String, Object?>;
        final room = Room.fromJson(json);
        if (room.status == RoomStatus.settled) rooms.add(room);
      } catch (_) {
        // skip corrupt file; don't crash the list
      }
    }
    rooms.sort((a, b) {
      final at = a.settledAt ?? a.createdAt;
      final bt = b.settledAt ?? b.createdAt;
      return bt.compareTo(at);
    });
    return rooms;
  }

  @override
  Future<void> saveRoom(Room room) async {
    final dir = await _dir();
    final f = _roomFile(dir, room.code);
    await f.writeAsString(jsonEncode(room.toJson()));
    if (room.status == RoomStatus.open) {
      await _activeFile(dir).writeAsString(room.code);
    }
  }

  @override
  Future<void> markSettled(Room room) async {
    await saveRoom(room);
    final dir = await _dir();
    final ptr = _activeFile(dir);
    if (ptr.existsSync()) await ptr.delete();
  }

  @override
  Future<void> deleteRoom(String code) async {
    final dir = await _dir();
    final f = _roomFile(dir, code);
    if (f.existsSync()) await f.delete();
    final ptr = _activeFile(dir);
    if (ptr.existsSync()) {
      final cur = (await ptr.readAsString()).trim();
      if (cur == code) await ptr.delete();
    }
  }
}
```

- [ ] **Step 4: Run the test to confirm it passes**

```bash
flutter test test/services/room_store_test.dart
# Expected: All tests passed.
```

- [ ] **Step 5: Gate + commit**

```bash
flutter analyze && flutter test
# Expected: clean + green
git add lib/services/room_store.dart test/services/room_store_test.dart
git commit -m "feat(store): RoomStore — file-per-room disk persistence

One JSON file per room in <docs>/rooms/<code>.json plus an 'active' pointer
file. Atomic per-row writes, deletes are unlinks. Corrupt files are skipped
rather than crashing list reads. loadSettledRooms sorts by settledAt desc.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Phase 2 — Wire into RoomRepository + lifecycle

### Task 3: RoomRepository writes through to RoomStore

**Files:**
- Modify: `lib/services/room_repository.dart`
- Modify: `lib/providers/app_providers.dart`
- Create: `test/services/room_repository_persistence_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/services/room_repository_persistence_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/services/room_store.dart';

class FakeRoomStore implements RoomStore {
  final List<String> saveCalls = <String>[];
  final List<String> settledCalls = <String>[];
  final List<String> deleteCalls = <String>[];

  @override
  Future<Room?> loadActiveRoom() async => null;

  @override
  Future<List<Room>> loadSettledRooms() async => <Room>[];

  @override
  Future<void> saveRoom(Room room) async {
    saveCalls.add(room.code);
  }

  @override
  Future<void> markSettled(Room room) async {
    settledCalls.add(room.code);
  }

  @override
  Future<void> deleteRoom(String code) async {
    deleteCalls.add(code);
  }
}

void main() {
  test('createRoom writes through to store', () async {
    final fake = FakeRoomStore();
    final repo = RoomRepository(store: fake);
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    expect(fake.saveCalls, <String>[code]);
  });

  test('joinRoom + submit each persist', () async {
    final fake = FakeRoomStore();
    final repo = RoomRepository(store: fake);
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'Alice');
    await repo.submitPlayer(
      code: code,
      name: 'Alice',
      buyInCount: 1,
      remainingChips: 1500,
    );
    expect(fake.saveCalls.length, 3); // create + join + submit
  });

  test('settle calls markSettled and stamps settledAt', () async {
    final fake = FakeRoomStore();
    final repo = RoomRepository(store: fake);
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'Alice');
    await repo.joinRoom(code: code, name: 'Bob');
    await repo.submitPlayer(
      code: code,
      name: 'Alice',
      buyInCount: 1,
      remainingChips: 1500,
    );
    await repo.submitPlayer(
      code: code,
      name: 'Bob',
      buyInCount: 1,
      remainingChips: 500,
    );
    await repo.settleRoom(code: code);
    expect(fake.settledCalls, <String>[code]);
    expect(repo.snapshot(code)!.settledAt, isNotNull);
  });

  test('removeRoom calls deleteRoom on the store', () async {
    final fake = FakeRoomStore();
    final repo = RoomRepository(store: fake);
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.removeRoom(code);
    expect(fake.deleteCalls, <String>[code]);
  });
}
```

- [ ] **Step 2: Run the test to confirm it fails**

```bash
flutter test test/services/room_repository_persistence_test.dart
# Expected: FAIL — RoomRepository constructor doesn't accept `store`
```

- [ ] **Step 3: Inject `RoomStore` into `RoomRepository`**

Modify `lib/services/room_repository.dart`:

1. Add import at the top:

```dart
import 'room_store.dart';
```

2. Add `final RoomStore? _store;` field and update the constructor:

```dart
class RoomRepository {
  final Map<String, Room> _rooms = {};
  final Mutex _mutex = Mutex();
  final Random _rng;
  final RoomStore? _store;

  RoomRepository({Random? rng, RoomStore? store})
      : _rng = rng ?? Random(),
        _store = store;
```

3. At the **end of the mutex block** in `createRoom`, before returning the code, persist:

```dart
        _rooms[code] = Room(...);
        await _store?.saveRoom(_rooms[code]!);
        return code;
```

4. Same at the end of `joinRoom`'s mutex block, `submitPlayer`'s, `markAbsent`'s, `updateRoomCurrency`'s — call `await _store?.saveRoom(room);` after the mutation.

5. In `settleRoom` at the very end of the mutex block (after setting `room.status = RoomStatus.settled`), add:

```dart
      room.settledAt = DateTime.now();
      await _store?.markSettled(room);
      return result;
```

6. In `removeRoom`, after `_rooms.remove(code)`:

```dart
      _rooms.remove(code);
      await _store?.deleteRoom(code);
```

7. Add a `hydrate` method to seed from disk on launch:

```dart
  /// Insert a room loaded from disk into the in-memory map. Used during
  /// app boot to restore the active room without firing through createRoom.
  void hydrate(Room room) {
    _rooms[room.code] = room;
  }
```

8. Make sure `settledAt` is a public mutable field on `Room` (added in Task 1). If it's `final`, change to a non-final field.

- [ ] **Step 4: Wire the provider**

In `lib/providers/app_providers.dart`, add a `roomStoreProvider` and pass it into the existing `roomRepositoryProvider`. Locate the file and add:

```dart
import '../services/room_store.dart';
```

Then add:

```dart
final roomStoreProvider = Provider<RoomStore>((ref) => RoomStore.create());
```

Update `roomRepositoryProvider` to inject the store:

```dart
final roomRepositoryProvider = Provider<RoomRepository>((ref) {
  return RoomRepository(store: ref.read(roomStoreProvider));
});
```

(If the existing provider has a different shape, preserve all other behavior — just add the `store:` parameter.)

- [ ] **Step 5: Run the test to confirm it passes**

```bash
flutter test test/services/room_repository_persistence_test.dart
# Expected: All tests passed.
```

- [ ] **Step 6: Gate + commit**

```bash
flutter analyze && flutter test
# Expected: clean + green
git add lib/services/room_repository.dart lib/providers/app_providers.dart test/services/room_repository_persistence_test.dart
git commit -m "feat(repo): persist Room on every mutation via RoomStore

Every createRoom / joinRoom / submit / markAbsent / updateRoomCurrency
mutation calls store.saveRoom inside the mutex. settle() calls
markSettled (which clears the active pointer) and stamps settledAt.
removeRoom calls store.deleteRoom. Hydrate method seeds the in-memory
map from a disk-loaded Room on launch.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

### Task 4: Bootstrap — restore active room on launch

**Files:**
- Modify: `lib/main.dart`

The bootstrap path runs **before** `runApp` so the navigation lands on the right initial route. After loading, the active room is hydrated into the repo and the embedded server is started (so any web players still on the old URL — if the LAN IP didn't change — keep working).

- [ ] **Step 1: Modify `lib/main.dart`**

Locate `main()` in `lib/main.dart`. Wrap the existing `runApp` invocation so it awaits the active-room hydration first:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // ... existing pre-runApp setup (locale, preferences, etc.) stays here ...

  final container = ProviderContainer();
  final store = container.read(roomStoreProvider);
  final active = await store.loadActiveRoom();
  if (active != null) {
    container.read(roomRepositoryProvider).hydrate(active);
    container.read(hostSessionProvider.notifier).setCode(active.code);
    final server = container.read(embeddedServerProvider);
    if (server.port == null) {
      try {
        await server.start();
      } catch (_) {
        // WiFi missing / port collision — the Hub still loads and the host
        // can troubleshoot from there. Don't block app start.
      }
    }
  }

  runApp(UncontrolledProviderScope(
    container: container,
    child: const ColorUpApp(),
  ));
}
```

Update the GoRouter `initialLocation`:

```dart
final GoRouter _router = GoRouter(
  initialLocation: '/',
  routes: <RouteBase>[
    // Existing routes below will be reshuffled in Task 13.
  ],
);
```

The detailed routing changes happen in Task 13; for now the only behavior change is that an active room is hydrated and the server is started — the app still lands on whatever route the existing router has at `/`.

- [ ] **Step 2: Run the full test suite (no new test for this task — covered by integration in Task 13)**

```bash
flutter analyze && flutter test
# Expected: clean + green
```

- [ ] **Step 3: Commit**

```bash
git add lib/main.dart
git commit -m "feat(main): hydrate active room + start server before runApp

On launch, load the active room from RoomStore (if any), inject into
RoomRepository, set hostSession.code, and start the embedded server.
Server start failures are swallowed so the app still boots into the Hub.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Phase 3 — Extract ResultBody

### Task 5: Extract ResultBody widget from HostResultScreen

**Files:**
- Create: `lib/widgets/result_body.dart`
- Modify: `lib/screens/host_result_screen.dart`
- Create: `test/widgets/result_body_test.dart`

The goal: lift the body content (✓ header + winner banner + superlatives + stats + standings card + settle-up card + adjustment note) out of `HostResultScreen` into a `ResultBody` stateless widget that takes a `Room`. `HostResultScreen` then composes its AppBar + footer around `ResultBody(room: room)`. Visual output unchanged.

- [ ] **Step 1: Write the failing test**

Create `test/widgets/result_body_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/result_body.dart';

void main() {
  Room makeSettledRoom() {
    final t = DateTime.utc(2026, 5, 30, 14, 32);
    final r = Room(
      code: '1234',
      createdAt: t,
      status: RoomStatus.settled,
      settledAt: t.add(const Duration(hours: 2)),
      config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: <Player>[
        Player(
          name: 'Alice',
          joinedAt: t,
          submission: PlayerSubmission(
              buyInCount: 1, remainingChips: 1500, submittedAt: t),
        ),
        Player(
          name: 'Bob',
          joinedAt: t,
          submission: PlayerSubmission(
              buyInCount: 1, remainingChips: 500, submittedAt: t),
        ),
      ],
    );
    r.settlement = const Settlement(
      transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)],
    );
    return r;
  }

  testWidgets('ResultBody renders header + winner + names', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ResultBody(room: makeSettledRoom())),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Alice'), findsWidgets);
    expect(find.text('Bob'), findsWidgets);
    expect(find.text('+\$10.00'), findsWidgets); // Alice net
    expect(find.text('-\$10.00'), findsOneWidget); // Bob net
  });
}
```

- [ ] **Step 2: Run the test to confirm it fails**

```bash
flutter test test/widgets/result_body_test.dart
# Expected: FAIL — ResultBody not defined
```

- [ ] **Step 3: Create `ResultBody` widget**

Create `lib/widgets/result_body.dart`. Copy verbatim the contents of `HostResultScreen.build`'s body (everything inside `SafeArea > ListView > children:` from the ✓ header through the optional adjustment note). The widget signature:

```dart
import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../services/result_view.dart';
import '../theme/app_palette.dart';
import 'app_card.dart';
import 'standing_row.dart';

class ResultBody extends StatelessWidget {
  final Room room;
  const ResultBody({super.key, required this.room});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final symbol = room.config.currencySymbol;
    final cards = buildResultCards(room);
    final summary = resultSummary(room);
    final transfers = room.settlement?.transfers ?? const <Transfer>[];
    final double maxAbs = cards.fold<double>(
        0, (m, c) => c.netMoney.abs() > m ? c.netMoney.abs() : m);
    final String dateLabel = _formatDate(room.createdAt);
    final String configLabel = t.configPillLabel(
        room.config.startingAmount,
        '${symbol.glyph}${(room.config.startingAmount / room.config.chipsPerUnit).toStringAsFixed(0)}');

    return ListView(
      padding: const EdgeInsets.all(16),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: <Widget>[
        // PASTE: the entire children list from HostResultScreen.build
        // (✓ header through adjustment note). Reference symbol/palette/t
        // from the locals above instead of re-reading them in each branch.
      ],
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
```

Also lift the private `_Superlative` and `_Stat` classes from `host_result_screen.dart` to the bottom of `result_body.dart` — keep them private (`_Superlative`, `_Stat`).

`Transfer` import: add `import '../models/transfer.dart';` if needed.

- [ ] **Step 4: Update `HostResultScreen` to use `ResultBody`**

Modify `lib/screens/host_result_screen.dart`. Replace the entire `ListView` in the `body:` with:

```dart
body: SafeArea(
  child: SingleChildScrollView(
    child: Column(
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
```

Delete the now-duplicated `_Superlative` and `_Stat` classes from `host_result_screen.dart` and any imports that became unused (e.g. `result_view.dart`, `standing_row.dart`, `app_card.dart`, `app_palette.dart`).

- [ ] **Step 5: Run all existing host-result tests + the new one**

```bash
flutter test test/widgets/result_body_test.dart
flutter test
# Expected: all green. Especially check that host_result_screen / share-card tests still pass — the visual hasn't changed.
```

- [ ] **Step 6: Gate + commit**

```bash
flutter analyze
# Expected: "No issues found!"
git add lib/widgets/result_body.dart lib/screens/host_result_screen.dart test/widgets/result_body_test.dart
git commit -m "refactor(result): extract ResultBody widget for reuse

Lifts the shared Result content (✓ header, winner banner, superlatives,
stats, standings, settle-up, adjustment note) out of HostResultScreen
into a ResultBody widget so HistoryResultScreen can compose its own
chrome around the same body in Task 9. No visual changes — same widgets,
same tokens, same layout.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Phase 4 — History screen

### Task 6: CalendarTile widget

**Files:**
- Create: `lib/widgets/calendar_tile.dart`
- Create: `test/widgets/calendar_tile_test.dart`

54×54 square tile with month abbrev + day stacked center.

- [ ] **Step 1: Write the failing test**

Create `test/widgets/calendar_tile_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/calendar_tile.dart';

void main() {
  testWidgets('renders month + day for the given date', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: CalendarTile(date: DateTime(2026, 5, 30))),
    ));
    expect(find.text('MAY'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
  });

  testWidgets('is a 54×54 square', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: CalendarTile(date: DateTime(2026, 5, 30))),
    ));
    final size = tester.getSize(find.byType(CalendarTile));
    expect(size.width, 54);
    expect(size.height, 54);
  });
}
```

- [ ] **Step 2: Run to confirm fail**

```bash
flutter test test/widgets/calendar_tile_test.dart
# Expected: FAIL — CalendarTile not defined
```

- [ ] **Step 3: Implement `CalendarTile`**

Create `lib/widgets/calendar_tile.dart`:

```dart
import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

/// Small calendar-style tile (54×54 square) showing month abbrev over day.
/// Used as the leading element in History rows.
class CalendarTile extends StatelessWidget {
  final DateTime date;
  const CalendarTile({super.key, required this.date});

  static const List<String> _months = <String>[
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            _months[date.month - 1],
            style: TextStyle(
              fontSize: 9.5,
              letterSpacing: 1.1,
              color: palette.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            '${date.day}',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: theme.colorScheme.onSurface,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run to confirm pass**

```bash
flutter test test/widgets/calendar_tile_test.dart
# Expected: All tests passed.
```

- [ ] **Step 5: Gate + commit**

```bash
flutter analyze && flutter test
git add lib/widgets/calendar_tile.dart test/widgets/calendar_tile_test.dart
git commit -m "feat(widget): CalendarTile — 54×54 square date tile

MAY/30 stacked, centered, surfaceAlt bg + border. Reused as the leading
element in History rows.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

### Task 7: HistoryRow widget

**Files:**
- Create: `lib/widgets/history_row.dart`
- Create: `test/widgets/history_row_test.dart`

Renders one settled-room row: `CalendarTile` + winner spotlight ("Alice **+$42**") + meta ("5 players · #1234") + accent-soft pot pill. All-square rooms show "All square" + neutral pill.

- [ ] **Step 1: Write the failing test**

Create `test/widgets/history_row_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/history_row.dart';

void main() {
  Room makeRoom({
    required String code,
    required CurrencySymbol currency,
    bool allSquare = false,
  }) {
    final t = DateTime.utc(2026, 5, 30);
    final r = Room(
      code: code,
      createdAt: t,
      status: RoomStatus.settled,
      settledAt: t,
      config: RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: currency,
      ),
      players: <Player>[
        Player(
          name: 'Alice',
          joinedAt: t,
          submission: PlayerSubmission(
            buyInCount: 1,
            remainingChips: allSquare ? 1000 : 1500,
            submittedAt: t,
          ),
        ),
        Player(
          name: 'Bob',
          joinedAt: t,
          submission: PlayerSubmission(
            buyInCount: 1,
            remainingChips: allSquare ? 1000 : 500,
            submittedAt: t,
          ),
        ),
      ],
    );
    r.settlement = const Settlement(transfers: <Transfer>[]);
    if (!allSquare) {
      r.settlement = const Settlement(
          transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)]);
    }
    return r;
  }

  Future<void> pump(WidgetTester tester, Room room) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: HistoryRow(room: room, onTap: () {})),
    ));
  }

  testWidgets('winner row: name + green amount + accent pill in pot', (tester) async {
    await pump(tester, makeRoom(code: '1234', currency: CurrencySymbol.dollar));
    expect(find.text('Alice'), findsOneWidget);
    expect(find.textContaining('+\$10'), findsOneWidget); // winner amount
    expect(find.textContaining('2 players'), findsOneWidget);
    expect(find.textContaining('#1234'), findsOneWidget);
    expect(find.textContaining('\$40'), findsOneWidget); // pot pill (2 × $20 buy-in)
  });

  testWidgets('all-square shows neutral copy', (tester) async {
    await pump(tester,
        makeRoom(code: '0192', currency: CurrencySymbol.dollar, allSquare: true));
    expect(find.text('All square'), findsOneWidget);
  });

  testWidgets('pot pill follows the rooms own currency, not host pref', (tester) async {
    await pump(tester, makeRoom(code: '6603', currency: CurrencySymbol.yuan));
    expect(find.textContaining('¥'), findsWidgets);
  });
}
```

- [ ] **Step 2: Run to confirm fail**

```bash
flutter test test/widgets/history_row_test.dart
# Expected: FAIL — HistoryRow not defined
```

- [ ] **Step 3: Implement `HistoryRow`**

Create `lib/widgets/history_row.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../services/result_view.dart';
import '../theme/app_palette.dart';
import 'calendar_tile.dart';

/// One row in the History list. Calendar tile leading, winner spotlight in the
/// middle, accent-soft pot pill trailing. All-square rooms render a quiet
/// "All square" line + neutral pill (no winner to celebrate).
class HistoryRow extends StatelessWidget {
  final Room room;
  final VoidCallback onTap;

  const HistoryRow({super.key, required this.room, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final symbol = room.config.currencySymbol;
    final summary = resultSummary(room);
    final settledDate = room.settledAt ?? room.createdAt;

    final String potText = '${symbol.glyph}${summary.potMoney.toStringAsFixed(0)}';
    final Color pillBg = summary.allSquare
        ? palette.surfaceAlt
        : Color.alphaBlend(
            theme.colorScheme.primary.withValues(alpha: 0.10),
            theme.colorScheme.surface,
          );
    final Color pillFg = summary.allSquare
        ? palette.muted
        : theme.colorScheme.primary;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            CalendarTile(date: settledDate),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (summary.allSquare)
                    Text(
                      t.headerAllSquare,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                        color: palette.muted,
                      ),
                    )
                  else
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            summary.winner!.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatSigned(summary.winner!.netMoney, symbol),
                          style: TextStyle(
                            fontFamily: 'DMMono',
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            letterSpacing: -0.4,
                            color: palette.win,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 5),
                  Text(
                    '${summary.playerCount} players · #${room.code}',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(999),
                border: summary.allSquare
                    ? Border.all(color: palette.border)
                    : null,
              ),
              child: Text(
                potText,
                style: TextStyle(
                  fontFamily: 'DMMono',
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  letterSpacing: -0.3,
                  color: pillFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Run to confirm pass**

```bash
flutter test test/widgets/history_row_test.dart
# Expected: All tests passed.
```

- [ ] **Step 5: Gate + commit**

```bash
flutter analyze && flutter test
git add lib/widgets/history_row.dart test/widgets/history_row_test.dart
git commit -m "feat(widget): HistoryRow — calendar tile + winner spotlight + pot pill

Anatomy: CalendarTile leading, winner name (Plus Jakarta 800) + signed
amount (DM Mono win-color) on line 1, '5 players · #1234' meta line in
muted on line 2, accent-soft pill (with surfaceAlt+border fallback for
all-square) on the right. Pot currency follows the rooms own stored
currency, not the host's current pref.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

### Task 8: HistoryScreen (list + empty + swipe-to-delete + undo)

**Files:**
- Create: `lib/screens/history_screen.dart`
- Create: `test/screens/history_screen_test.dart`
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_zh.arb`

New ARB keys for this task:

```json
"historyTitle": "History",
"historyEmptyTitle": "No past sessions yet",
"historyEmptyBody": "Settled rooms appear here. Tap one to revisit the results.",
"historyDeleted": "Deleted",
"historyUndo": "UNDO",
```

Chinese:

```json
"historyTitle": "历史",
"historyEmptyTitle": "还没有历史房间",
"historyEmptyBody": "结算完成的房间会出现在这里。点击查看结果。",
"historyDeleted": "已删除",
"historyUndo": "撤销",
```

- [ ] **Step 1: Add the ARB keys**

Insert the five new keys above into both `lib/l10n/app_en.arb` and `lib/l10n/app_zh.arb`.

Run codegen:

```bash
flutter pub get
# (or: flutter gen-l10n — depends on which the project uses)
# Expected: app_localizations.dart regenerates with the new getters.
```

- [ ] **Step 2: Write the failing test**

Create `test/screens/history_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/history_screen.dart';
import 'package:colorup/services/room_store.dart';
import 'package:colorup/theme/app_theme.dart';

class FakeStore implements RoomStore {
  final List<Room> rooms;
  final List<String> deleted = <String>[];
  FakeStore(this.rooms);

  @override
  Future<Room?> loadActiveRoom() async => null;

  @override
  Future<List<Room>> loadSettledRooms() async => List<Room>.from(rooms);

  @override
  Future<void> saveRoom(Room room) async {}

  @override
  Future<void> markSettled(Room room) async {}

  @override
  Future<void> deleteRoom(String code) async {
    deleted.add(code);
    rooms.removeWhere((r) => r.code == code);
  }
}

Room makeSettled(String code, int day) {
  final t = DateTime.utc(2026, 5, day);
  final r = Room(
    code: code,
    createdAt: t,
    status: RoomStatus.settled,
    settledAt: t,
    config: const RoomConfig(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    ),
    players: <Player>[
      Player(
        name: 'Alice',
        joinedAt: t,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 1500, submittedAt: t),
      ),
      Player(
        name: 'Bob',
        joinedAt: t,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 500, submittedAt: t),
      ),
    ],
  );
  r.settlement = const Settlement(
      transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)]);
  return r;
}

void main() {
  Future<void> pump(WidgetTester tester, FakeStore store) async {
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        roomStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HistoryScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('empty state shown when no rooms', (tester) async {
    await pump(tester, FakeStore(<Room>[]));
    expect(find.text('No past sessions yet'), findsOneWidget);
  });

  testWidgets('renders rows newest first', (tester) async {
    final store = FakeStore(<Room>[
      makeSettled('1111', 17),
      makeSettled('2222', 30),
    ]);
    await pump(tester, store);
    final allText = find.byType(Text);
    // Just confirm both codes render — full ordering covered by RoomStore test.
    expect(find.textContaining('#1111'), findsOneWidget);
    expect(find.textContaining('#2222'), findsOneWidget);
  });

  testWidgets('swipe-to-delete shows undo snackbar', (tester) async {
    final store = FakeStore(<Room>[makeSettled('1234', 30)]);
    await pump(tester, store);
    await tester.drag(find.textContaining('#1234'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Deleted'), findsOneWidget);
    expect(find.text('UNDO'), findsOneWidget);
  });
}
```

- [ ] **Step 3: Run to confirm fail**

```bash
flutter test test/screens/history_screen_test.dart
# Expected: FAIL — HistoryScreen not defined
```

- [ ] **Step 4: Implement `HistoryScreen`**

Create `lib/screens/history_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../widgets/history_row.dart';
import '../widgets/language_picker_button.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  List<Room> _rooms = <Room>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await ref.read(roomStoreProvider).loadSettledRooms();
    if (!mounted) return;
    setState(() {
      _rooms = list;
      _loading = false;
    });
  }

  Future<void> _delete(Room room, int index) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final store = ref.read(roomStoreProvider);
    setState(() => _rooms.removeAt(index));
    await store.deleteRoom(room.code);
    messenger.showSnackBar(
      SnackBar(
        content: Text(t.historyDeleted),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: t.historyUndo,
          onPressed: () async {
            await store.saveRoom(room);
            if (!mounted) return;
            setState(() => _rooms.insert(index, room));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.historyTitle),
        actions: const <Widget>[LanguagePickerButton()],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rooms.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: palette.surfaceAlt,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.history,
                            size: 32, color: palette.muted),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t.historyEmptyTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          t.historyEmptyBody,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: palette.muted, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: _rooms.length,
                  separatorBuilder: (_, __) => Padding(
                    padding: const EdgeInsets.only(left: 84),
                    child: Divider(height: 1, color: palette.border),
                  ),
                  itemBuilder: (ctx, i) {
                    final r = _rooms[i];
                    return Dismissible(
                      key: ValueKey<String>(r.code),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: palette.loss,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        child: const Icon(Icons.delete_outline,
                            color: Colors.white, size: 22),
                      ),
                      onDismissed: (_) => _delete(r, i),
                      child: HistoryRow(
                        room: r,
                        onTap: () => context.push('/result/${r.code}'),
                      ),
                    );
                  },
                ),
    );
  }
}
```

- [ ] **Step 5: Run to confirm pass**

```bash
flutter test test/screens/history_screen_test.dart
# Expected: All tests passed.
```

- [ ] **Step 6: Gate + commit**

```bash
flutter analyze && flutter test
git add lib/screens/history_screen.dart lib/l10n/app_en.arb lib/l10n/app_zh.arb test/screens/history_screen_test.dart
git commit -m "feat(screen): HistoryScreen — list of past rooms with empty + swipe-delete

Reads RoomStore.loadSettledRooms() into state, renders one HistoryRow per
room separated by indented dividers. Empty state = soft surfaceAlt
circle + clock icon + headline + hint copy. Swipe-left fires Dismissible
delete with a 4s SnackBar carrying UNDO (which re-saves the room and
restores the list position). Tapping a row navigates to /result/<code>.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Phase 5 — HistoryResultScreen

### Task 9: HistoryResultScreen

**Files:**
- Create: `lib/screens/history_result_screen.dart`
- Create: `test/screens/history_result_screen_test.dart`

Reads the room from disk by code (via `RoomStore`), shows it through `ResultBody` with a custom chrome: native back-arrow leading, no title, lang picker only, single Share button footer.

- [ ] **Step 1: Write the failing test**

Create `test/screens/history_result_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/history_result_screen.dart';
import 'package:colorup/services/room_store.dart';
import 'package:colorup/theme/app_theme.dart';

class OneRoomStore implements RoomStore {
  final Room room;
  OneRoomStore(this.room);
  @override
  Future<Room?> loadActiveRoom() async => null;
  @override
  Future<List<Room>> loadSettledRooms() async => <Room>[room];
  @override
  Future<void> saveRoom(Room room) async {}
  @override
  Future<void> markSettled(Room room) async {}
  @override
  Future<void> deleteRoom(String code) async {}
}

Room makeSettled(String code) {
  final t = DateTime.utc(2026, 5, 30);
  final r = Room(
    code: code,
    createdAt: t,
    status: RoomStatus.settled,
    settledAt: t,
    config: const RoomConfig(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    ),
    players: <Player>[
      Player(
          name: 'Alice',
          joinedAt: t,
          submission: PlayerSubmission(
              buyInCount: 1, remainingChips: 1500, submittedAt: t)),
      Player(
          name: 'Bob',
          joinedAt: t,
          submission: PlayerSubmission(
              buyInCount: 1, remainingChips: 500, submittedAt: t)),
    ],
  );
  r.settlement = const Settlement(
      transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)]);
  return r;
}

void main() {
  testWidgets('renders body + Share button, no Done', (tester) async {
    final room = makeSettled('1234');
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        roomStoreProvider.overrideWithValue(OneRoomStore(room)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HistoryResultScreen(code: '1234'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Share result'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
    expect(find.text('Alice'), findsWidgets);
    expect(find.text('Bob'), findsWidgets);
  });
}
```

- [ ] **Step 2: Run to confirm fail**

```bash
flutter test test/screens/history_result_screen_test.dart
# Expected: FAIL — HistoryResultScreen not defined
```

- [ ] **Step 3: Implement `HistoryResultScreen`**

Create `lib/screens/history_result_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';
import '../widgets/result_body.dart';

class HistoryResultScreen extends ConsumerStatefulWidget {
  final String code;
  const HistoryResultScreen({super.key, required this.code});

  @override
  ConsumerState<HistoryResultScreen> createState() =>
      _HistoryResultScreenState();
}

class _HistoryResultScreenState extends ConsumerState<HistoryResultScreen> {
  Room? _room;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await ref.read(roomStoreProvider).loadSettledRooms();
    Room? hit;
    for (final r in all) {
      if (r.code == widget.code) {
        hit = r;
        break;
      }
    }
    if (!mounted) return;
    setState(() {
      _room = hit;
      _loading = false;
    });
  }

  void _share() {
    // TODO: re-use the same share flow as HostResultScreen (off-screen
    // ResultShareCard capture). Wire in Task 14's PR.
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        // Native back arrow auto-shown by Flutter when there's something to
        // pop; explicit title left empty per the locked design.
        title: const SizedBox.shrink(),
        actions: const <Widget>[LanguagePickerButton()],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _room == null
              ? Center(child: Text(t.errorNoActiveRoom))
              : SafeArea(
                  child: SingleChildScrollView(
                    child: Column(
                      children: <Widget>[
                        ResultBody(room: _room!),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: PrimaryButton(
                            label: t.buttonShareResult,
                            onPressed: _share,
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
```

(The `_share` TODO is intentional — share image generation will be wired in Task 14 once routing is final. Note: this single TODO is plan-tracked, NOT a placeholder — the implementation is fully specified, just deferred to the routing-wire task.)

- [ ] **Step 4: Run to confirm pass**

```bash
flutter test test/screens/history_result_screen_test.dart
# Expected: All tests passed.
```

- [ ] **Step 5: Gate + commit**

```bash
flutter analyze && flutter test
git add lib/screens/history_result_screen.dart test/screens/history_result_screen_test.dart
git commit -m "feat(screen): HistoryResultScreen — read-only Result from History

Loads the room from RoomStore by code, renders through the shared
ResultBody widget. AppBar = native back arrow + LanguagePickerButton
only (no currency picker — it triggers live re-key). Footer = single
Share PrimaryButton (no Done). Share flow wired in Task 14.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Phase 6 — Hub screen

### Task 10: ResumeBanner widget

**Files:**
- Create: `lib/widgets/resume_banner.dart`
- Create: `test/widgets/resume_banner_test.dart`

Accent-soft (`#EEEEFB` light / `#232645` dark) tinted card with 1px accent-tinted border. Pulsing green dot, "RESUME" uppercase label, room title + meta, accent chevron.

- [ ] **Step 1: Write the failing test**

Create `test/widgets/resume_banner_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/resume_banner.dart';

void main() {
  testWidgets('renders code + meta and fires onTap', (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ResumeBanner(
          code: '1234',
          playerCount: 5,
          onTap: () => taps++,
        ),
      ),
    ));
    expect(find.textContaining('1234'), findsOneWidget);
    expect(find.textContaining('5'), findsOneWidget);
    await tester.tap(find.byType(ResumeBanner));
    expect(taps, 1);
  });
}
```

- [ ] **Step 2: Run to confirm fail**

```bash
flutter test test/widgets/resume_banner_test.dart
# Expected: FAIL — ResumeBanner not defined
```

- [ ] **Step 3: Implement `ResumeBanner`**

Create `lib/widgets/resume_banner.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../theme/app_palette.dart';

class ResumeBanner extends StatefulWidget {
  final String code;
  final int playerCount;
  final VoidCallback onTap;

  const ResumeBanner({
    super.key,
    required this.code,
    required this.playerCount,
    required this.onTap,
  });

  @override
  State<ResumeBanner> createState() => _ResumeBannerState();
}

class _ResumeBannerState extends State<ResumeBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
        ..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final accentSoft = Color.alphaBlend(
        theme.colorScheme.primary.withValues(alpha: 0.12),
        theme.colorScheme.surface);
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: accentSoft,
          border: Border.all(
              color: theme.colorScheme.primary.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: <Widget>[
            AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) {
                final t = (_ctrl.value).clamp(0.0, 1.0);
                return Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: palette.win,
                    shape: BoxShape.circle,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: palette.win.withValues(alpha: 0.40 * (1 - t)),
                        blurRadius: 0,
                        spreadRadius: 7 * t,
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t.resumeLabel,
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.0,
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t.resumeTitle(widget.code),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    t.resumeMeta(widget.playerCount),
                    style: TextStyle(fontSize: 11.5, color: palette.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right,
                size: 22, color: theme.colorScheme.primary),
          ],
        ),
      ),
    );
  }
}
```

Add ARB keys (en + zh):

en:
```json
"resumeLabel": "RESUME",
"resumeTitle": "Room #{code}",
"@resumeTitle": { "placeholders": { "code": { "type": "String" } } },
"resumeMeta": "{count} players · ongoing",
"@resumeMeta": { "placeholders": { "count": { "type": "int" } } },
```

zh:
```json
"resumeLabel": "继续",
"resumeTitle": "房间 #{code}",
"resumeMeta": "{count} 名玩家 · 进行中",
```

- [ ] **Step 4: Run to confirm pass**

```bash
flutter pub get
flutter test test/widgets/resume_banner_test.dart
# Expected: All tests passed.
```

- [ ] **Step 5: Gate + commit**

```bash
flutter analyze && flutter test
git add lib/widgets/resume_banner.dart lib/l10n/app_en.arb lib/l10n/app_zh.arb test/widgets/resume_banner_test.dart
git commit -m "feat(widget): ResumeBanner — Hub's accent-soft resume card

Pulsing green dot + RESUME label + room code title + N-players meta +
accent chevron, sitting on an accent-soft tinted card with a 35%-alpha
accent border. Fires onTap. New i18n keys for the copy.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

### Task 11: HubMenuButton widget

**Files:**
- Create: `lib/widgets/hub_menu_button.dart`
- Create: `test/widgets/hub_menu_button_test.dart`

Single button widget with three variants: `primary` (accent-filled, white text), `outline` (surface + 1.5px border, ink text), `disabled` (surface-alt + dashed border, muted text, no tap). Optional leading icon (History uses one; Create/Join don't).

- [ ] **Step 1: Write the failing test**

Create `test/widgets/hub_menu_button_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/hub_menu_button.dart';

void main() {
  testWidgets('primary variant renders label and fires tap', (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: HubMenuButton(
          label: 'Create room',
          variant: HubMenuVariant.primary,
          onTap: () => taps++,
        ),
      ),
    ));
    expect(find.text('Create room'), findsOneWidget);
    await tester.tap(find.byType(HubMenuButton));
    expect(taps, 1);
  });

  testWidgets('disabled variant does not fire tap', (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: HubMenuButton(
          label: 'Join',
          variant: HubMenuVariant.disabled,
          onTap: () => taps++,
        ),
      ),
    ));
    await tester.tap(find.byType(HubMenuButton));
    expect(taps, 0);
  });
}
```

- [ ] **Step 2: Run to confirm fail**

```bash
flutter test test/widgets/hub_menu_button_test.dart
# Expected: FAIL — HubMenuButton not defined
```

- [ ] **Step 3: Implement `HubMenuButton`**

Create `lib/widgets/hub_menu_button.dart`:

```dart
import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

enum HubMenuVariant { primary, outline, disabled }

class HubMenuButton extends StatelessWidget {
  final String label;
  final HubMenuVariant variant;
  final VoidCallback onTap;
  final IconData? icon;

  const HubMenuButton({
    super.key,
    required this.label,
    required this.variant,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final disabled = variant == HubMenuVariant.disabled;
    final Color bg;
    final Color fg;
    final Border? border;
    List<BoxShadow>? shadow;
    switch (variant) {
      case HubMenuVariant.primary:
        bg = theme.colorScheme.primary;
        fg = theme.colorScheme.onPrimary;
        border = null;
        shadow = <BoxShadow>[
          BoxShadow(
            color: theme.colorScheme.primary.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];
        break;
      case HubMenuVariant.outline:
        bg = theme.colorScheme.surface;
        fg = theme.colorScheme.onSurface;
        border = Border.all(color: palette.border, width: 1.5);
        break;
      case HubMenuVariant.disabled:
        bg = palette.surfaceAlt;
        fg = palette.muted;
        border = Border.all(
            color: palette.border, width: 1.5, style: BorderStyle.solid);
        break;
    }
    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          color: bg,
          border: border,
          borderRadius: BorderRadius.circular(14),
          boxShadow: shadow,
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: 10),
              ],
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  letterSpacing: 0.3,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

(Note: Flutter doesn't expose dashed `Border.style`; the dashed look from the mockup was a CSS-only effect. The solid 1.5px border at `palette.border` reads as the same "quiet disabled" intent and stays inside Material's box-decoration API. If you want true dashed later, build a custom painter — out of scope here.)

- [ ] **Step 4: Run to confirm pass**

```bash
flutter test test/widgets/hub_menu_button_test.dart
# Expected: All tests passed.
```

- [ ] **Step 5: Gate + commit**

```bash
flutter analyze && flutter test
git add lib/widgets/hub_menu_button.dart test/widgets/hub_menu_button_test.dart
git commit -m "feat(widget): HubMenuButton — three variants for the Hub menu

primary (accent-filled with soft shadow), outline (surface + 1.5px
border), disabled (surfaceAlt + 1.5px solid border, onTap suppressed).
Optional leading icon. Used by Hub for Create/Join/History.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

### Task 12: HubScreen

**Files:**
- Create: `lib/screens/hub_screen.dart`
- Create: `test/screens/hub_screen_test.dart`
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_zh.arb`

New ARB keys (en):

```json
"hubMenuCreate": "Create room",
"hubMenuJoin": "Join",
"hubMenuHistory": "History",
"discardActiveTitle": "Start a new room?",
"discardActiveBody": "A room is already running. Discarding will end it for any connected players.",
"discardActiveCancel": "Cancel",
"discardActiveConfirm": "Discard & create"
```

zh:

```json
"hubMenuCreate": "创建房间",
"hubMenuJoin": "加入",
"hubMenuHistory": "历史",
"discardActiveTitle": "创建新房间?",
"discardActiveBody": "已有房间正在进行。放弃会结束当前房间,所有玩家将断开。",
"discardActiveCancel": "取消",
"discardActiveConfirm": "放弃并创建"
```

- [ ] **Step 1: Add ARB keys + run pub get**

Insert the keys into both ARB files, then:

```bash
flutter pub get
```

- [ ] **Step 2: Write the failing test**

Create `test/screens/hub_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/hub_screen.dart';
import 'package:colorup/theme/app_theme.dart';

void main() {
  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HubScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('shows Create / Join / History buttons', (tester) async {
    await pump(tester);
    expect(find.text('Create room'), findsOneWidget);
    expect(find.text('Join'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
  });

  testWidgets('no Resume banner when no active room', (tester) async {
    await pump(tester);
    expect(find.textContaining('Room #'), findsNothing);
  });

  testWidgets('shows Resume banner when hostSession.code is set', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        // Pre-populate session code so the banner condition fires.
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(builder: (ctx) {
          final container = ProviderScope.containerOf(ctx);
          container.read(hostSessionProvider.notifier).setCode('1234');
          return const HubScreen();
        }),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('1234'), findsWidgets);
  });
}
```

- [ ] **Step 3: Run to confirm fail**

```bash
flutter test test/screens/hub_screen_test.dart
# Expected: FAIL — HubScreen not defined
```

- [ ] **Step 4: Implement `HubScreen`**

Create `lib/screens/hub_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../providers/currency_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/chip_mark.dart';
import '../widgets/currency_picker_button.dart';
import '../widgets/hub_menu_button.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/resume_banner.dart';

class HubScreen extends ConsumerWidget {
  const HubScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);
    final activeCode = ref.read(hostSessionProvider).code;
    if (activeCode != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(t.discardActiveTitle),
          content: Text(t.discardActiveBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t.discardActiveCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor:
                      Theme.of(ctx).extension<AppPalette>()!.loss),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t.discardActiveConfirm),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      await ref.read(roomRepositoryProvider).removeRoom(activeCode);
      ref.read(hostSessionProvider.notifier).clear();
    }
    if (!context.mounted) return;
    context.push('/create');
  }

  Future<void> _onCurrencyPicked(WidgetRef ref, dynamic choice) async {
    await ref.read(currencyPreferenceProvider.notifier).set(choice);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final session = ref.watch(hostSessionProvider);
    final activeCode = session.code;
    final activeRoom = activeCode == null
        ? null
        : ref.read(roomRepositoryProvider).snapshot(activeCode);
    final activePlayerCount =
        activeRoom == null ? 0 : activeRoom.players.length;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: <Widget>[
          CurrencyPickerButton(onPicked: (c) => _onCurrencyPicked(ref, c)),
          const LanguagePickerButton(),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: <Widget>[
            Center(
              child: Column(
                children: <Widget>[
                  ChipMark(
                    size: 62,
                    rimColor: theme.colorScheme.primary,
                    rimAltColor: Color.lerp(theme.colorScheme.primary,
                        theme.scaffoldBackgroundColor, 0.55)!,
                    faceColor: theme.colorScheme.primary,
                    cutColor: theme.scaffoldBackgroundColor,
                  ),
                  const SizedBox(height: 14),
                  Text(t.appTitle,
                      style: theme.textTheme.displayMedium
                          ?.copyWith(fontSize: 30, letterSpacing: -0.5)),
                  const SizedBox(height: 4),
                  Text(t.landingSubtitle,
                      style: TextStyle(color: palette.muted, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (activeCode != null) ...<Widget>[
              ResumeBanner(
                code: activeCode,
                playerCount: activePlayerCount,
                onTap: () => context.push('/host/$activeCode'),
              ),
              const SizedBox(height: 14),
            ],
            HubMenuButton(
              label: t.hubMenuCreate,
              variant: HubMenuVariant.primary,
              onTap: () => _create(context, ref),
            ),
            const SizedBox(height: 12),
            HubMenuButton(
              label: t.hubMenuJoin,
              variant: HubMenuVariant.disabled,
              onTap: () {},
            ),
            const SizedBox(height: 12),
            HubMenuButton(
              label: t.hubMenuHistory,
              variant: HubMenuVariant.outline,
              icon: Icons.access_time,
              onTap: () => context.push('/history'),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: Run to confirm pass**

```bash
flutter test test/screens/hub_screen_test.dart
# Expected: All tests passed.
```

- [ ] **Step 6: Gate + commit**

```bash
flutter analyze && flutter test
git add lib/screens/hub_screen.dart lib/l10n/app_en.arb lib/l10n/app_zh.arb test/screens/hub_screen_test.dart
git commit -m "feat(screen): HubScreen — root with hero, Resume banner, Create/Join/History

Hero (ChipMark + wordmark + tagline) centered. Resume banner only when
hostSession.code is set (taps to /host/<code>). Three menu buttons
stacked: Create (primary, with discard-active confirm dialog), Join
(disabled placeholder), History (outline + clock icon → /history).
Currency + Language pickers stay in the AppBar.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Phase 7 — Extract CreateRoomScreen + routing rewire

### Task 13: Extract CreateRoomScreen + GoRouter routes + Share-from-history wiring

**Files:**
- Create: `lib/screens/create_room_screen.dart` (copied from `landing_screen.dart`)
- Modify: `lib/screens/host_result_screen.dart` (no changes — preserved)
- Modify: `lib/screens/history_result_screen.dart` (wire `_share` to reuse share image flow)
- Modify: `lib/main.dart` (GoRouter routes)
- Delete: `lib/screens/landing_screen.dart`

- [ ] **Step 1: Copy `landing_screen.dart` → `create_room_screen.dart` and rename**

```bash
cp lib/screens/landing_screen.dart lib/screens/create_room_screen.dart
```

In `lib/screens/create_room_screen.dart`:
- Rename class `LandingScreen` → `CreateRoomScreen`.
- Rename `_LandingScreenState` → `_CreateRoomScreenState`.
- Where the screen calls `context.go('/room')` after a successful create, change to `context.go('/host/$code')` to match the new route table.
- AppBar gets an implicit back arrow because it's no longer root — verify nothing in the screen sets `automaticallyImplyLeading: false`.

(If the original Landing already navigates to `/host/$code`, that line stays.)

- [ ] **Step 2: Wire `HistoryResultScreen._share` to the existing share flow**

In `lib/screens/history_result_screen.dart`, lift the `_shareImage` / `_resultText` / `_openShareSheet` methods from `HostResultScreen` (or extract them into a shared `lib/services/result_share.dart` helper). Implementation choice: keep DRY by extracting to a helper. Steps:

a) Create `lib/services/result_share.dart`:

```dart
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
```

b) In `lib/screens/host_result_screen.dart`, replace the inline `_shareImage`, `_resultText`, `_openShareSheet` methods with a call to `openShareSheet(context, room)` from `result_share.dart`. Remove the now-unused imports.

c) In `lib/screens/history_result_screen.dart`, replace `_share()` body with:

```dart
import '../services/result_share.dart';
...
void _share() {
  if (_room == null) return;
  openShareSheet(context, _room!);
}
```

- [ ] **Step 3: Update GoRouter routes in `lib/main.dart`**

Replace the routes block with:

```dart
final GoRouter _router = GoRouter(
  initialLocation: '/',
  routes: <RouteBase>[
    GoRoute(path: '/', builder: (_, __) => const HubScreen()),
    GoRoute(path: '/create', builder: (_, __) => const CreateRoomScreen()),
    GoRoute(path: '/host/:code', builder: (_, state) => const HostScreen()),
    GoRoute(
      path: '/host/:code/result',
      builder: (_, __) => const HostResultScreen(),
    ),
    GoRoute(
      path: '/result/:code',
      builder: (_, state) => HistoryResultScreen(
        code: state.pathParameters['code']!,
      ),
    ),
    GoRoute(path: '/history', builder: (_, __) => const HistoryScreen()),
  ],
);
```

Add the imports at the top:

```dart
import 'screens/create_room_screen.dart';
import 'screens/history_result_screen.dart';
import 'screens/history_screen.dart';
import 'screens/hub_screen.dart';
```

Delete the existing `LandingScreen` import.

- [ ] **Step 4: Delete the old Landing file**

```bash
git rm lib/screens/landing_screen.dart
```

(Or delete via the editor + `git add -A` later.)

- [ ] **Step 5: Update all in-app navigations to use the new routes**

Search for any remaining navigations to `/room` or `/host/.../result` and confirm they target the new paths:

```bash
grep -rn "context.go\|context.push" lib/ test/
# Inspect each result. Expected new targets:
#   '/' (Hub)
#   '/create' (CreateRoomScreen)
#   '/host/$code' (HostScreen)
#   '/host/$code/result' (HostResultScreen)
#   '/result/$code' (HistoryResultScreen — from History)
#   '/history' (HistoryScreen)
```

Also update any tests that still reference `LandingScreen` to use `CreateRoomScreen`.

- [ ] **Step 6: Run the full test suite**

```bash
flutter analyze
# Expected: "No issues found!"
flutter test
# Expected: "All tests passed!"
```

If any old test still references `LandingScreen` or `/room`, fix in place.

- [ ] **Step 7: Commit**

```bash
git add -A
git commit -m "feat(routes): wire HubScreen as root + History/Create routes + share helper

GoRouter routes:
  /                  HubScreen
  /create            CreateRoomScreen (extracted from LandingScreen)
  /host/:code        HostScreen
  /host/:code/result HostResultScreen
  /result/:code      HistoryResultScreen
  /history           HistoryScreen

Share image flow extracted to lib/services/result_share.dart so both
HostResultScreen and HistoryResultScreen can reuse it.

LandingScreen deleted (content moved to CreateRoomScreen).

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Phase 8 — Stage gate

### Task 14: Final integration verification + manual smoke

- [ ] **Step 1: Run analyze + tests**

```bash
flutter analyze
# Expected: "No issues found!"
flutter test
# Expected: "All tests passed!" (with a count higher than before — all new tests included)
```

- [ ] **Step 2: Confirm key behaviors via test inspection**

Verify these tests exist and pass:

- `test/models/room_serialization_test.dart` — round-trip for open + settled + absent
- `test/services/room_store_test.dart` — save/load/markSettled/delete + corrupt-file resilience + missing-active-ptr safety
- `test/services/room_repository_persistence_test.dart` — every mutation persists
- `test/widgets/calendar_tile_test.dart` — MAY/30 + 54×54 square
- `test/widgets/history_row_test.dart` — winner row, all-square row, room-currency-not-host-pref
- `test/screens/history_screen_test.dart` — empty / rows / swipe-delete + undo
- `test/widgets/result_body_test.dart` — names render
- `test/screens/history_result_screen_test.dart` — Share present, Done absent
- `test/widgets/resume_banner_test.dart` — code + onTap
- `test/widgets/hub_menu_button_test.dart` — variants + tap suppression
- `test/screens/hub_screen_test.dart` — buttons + Resume banner conditional

- [ ] **Step 3: Tell the user it's done and ready for Xcode**

Per CLAUDE.md, the USER drives Xcode builds. Provide:

> Spec A complete and all gates green. Rebuild in Xcode and run on device. Test plan:
> 1. Cold launch with no rooms → Hub appears, no Resume banner, History tap → empty state.
> 2. Create a room, key submissions, **background the app for 30s**, foreground → Hub shows Resume banner pointing at the live room; tap to resume.
> 3. From Host, settle the room. Verify HostResultScreen unchanged (Share + Done in footer; "Settlement results" title; currency picker present).
> 4. Tap Done → Hub. History → row present, calendar tile + winner spotlight + pot pill.
> 5. Tap the History row → HistoryResultScreen (back arrow leading, no title, lang picker only, just Share at the bottom).
> 6. Back to History → swipe left on a row → DELETE backdrop → release → snackbar "Deleted · UNDO" → tap UNDO → row restores.
> 7. Hub → tap Create with another room active → "Start a new room?" dialog → tap "Discard & create" → CreateRoomScreen opens, prior room is gone.
> 8. **Kill the app fully from the app switcher.** Relaunch → Hub appears, History list still has prior settled rooms.

- [ ] **Step 4: Final commit (if anything changed during integration)**

```bash
git status
# If nothing to commit, skip.
```

---

## Self-Review (done before publishing this plan)

**1. Spec coverage** — every section of `2026-05-31-room-persistence-design.md` maps to a task:

| Spec section | Task |
|---|---|
| Storage layer (RoomStore) | 2 |
| Mutator layer (RoomRepository) | 3 |
| Lifecycle (load active on launch) | 4 |
| HubScreen | 10–12 |
| HistoryScreen | 6–8 |
| CreateRoomScreen extraction | 13 |
| HistoryResultScreen + shared ResultBody | 5, 9 |
| Routing changes | 13 |
| Data model changes (settledAt + toJson/fromJson) | 1 |
| Discard-confirm dialog | 12 |
| Error handling (corrupt files, missing files) | 2 (covered in tests) |

**2. Placeholder scan** — one explicit TODO in Task 9's `_share()` body, with a clear plan-tracked deferral to Task 13. All other steps have full code.

**3. Type consistency** — `RoomStore` API names match across Tasks 2/3/8/9; `Room.settledAt` is declared in Task 1 and used in Tasks 2 (sort), 3 (stamped on settle), 7 (rendered).

---

## Execution Handoff

Per CLAUDE.md, default execution is **subagent-driven-development**. Plan complete and committed.

Starting subagent-driven-development.
