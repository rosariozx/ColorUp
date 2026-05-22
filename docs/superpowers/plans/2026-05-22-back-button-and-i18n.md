# Back Button + i18n Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a leave-room flow to the host screen and end-to-end i18n (host Flutter UI + player browser UI) with English and Chinese Simplified, auto-detecting locale and allowing user override.

**Architecture:** Standard Flutter `flutter_localizations`/ARB stack for the host UI. Riverpod `LocaleNotifier` backed by `shared_preferences` for the host's manual override. The embedded HTTP server detects the player browser's locale from `Accept-Language` and injects a `<script>window.T = {...}</script>` block into the served HTML templates. `RoomError` is refactored to carry a `RoomErrorCode` enum so both surfaces can localize server-side errors via their own string tables.

**Tech Stack:** Flutter 3.44, Dart 3.12, `flutter_localizations` (SDK), `intl ^0.20`, `shared_preferences ^2.3`. No new packages beyond these.

**Working Directory:** `/Users/williamchen/Documents/GitHub/ColorUp/`. Branch `main`. Tasks 1–12 of the v2 implementation are committed; 23 tests pass; `flutter analyze` reports 0/0.

**Spec:** `docs/superpowers/specs/2026-05-22-back-button-and-i18n-design.md`.

---

## File Structure (delta from v2)

```
ColorUp/
├── l10n.yaml                             # NEW
├── pubspec.yaml                          # MODIFY: add deps + generate: true
├── lib/
│   ├── main.dart                         # MODIFY: async, SharedPreferences bootstrap
│   ├── app.dart                          # MODIFY: localizations + locale prop
│   ├── l10n/                             # NEW
│   │   ├── app_en.arb                    # NEW (source of truth)
│   │   └── app_zh.arb                    # NEW
│   ├── providers/
│   │   ├── app_providers.dart            # unchanged
│   │   └── locale_provider.dart          # NEW
│   ├── widgets/
│   │   ├── language_picker_button.dart   # NEW
│   │   └── ...                           # existing widgets get string updates
│   ├── screens/
│   │   ├── landing_screen.dart           # MODIFY: AppBar, localized
│   │   ├── host_screen.dart              # MODIFY: back btn, picker, localized, error-code dispatch
│   │   └── host_result_screen.dart       # MODIFY: localized, format adjustment from int
│   ├── services/
│   │   ├── room_repository.dart          # MODIFY: removeRoom, RoomErrorCode
│   │   ├── settlement.dart               # MODIFY: adjustmentChips: int?
│   │   ├── embedded_server.dart          # MODIFY: locale, T injection, localized errors
│   │   └── web_i18n.dart                 # NEW
│   └── models/
│       └── transfer.dart                 # MODIFY: Settlement.adjustmentChips
├── assets/
│   └── web/
│       ├── player.html                   # MODIFY: T script
│       ├── result.html                   # MODIFY: T script + read from T
│       └── player.js                     # MODIFY: read from T, fmt() helper
└── test/
    ├── settlement_test.dart              # MODIFY: assert adjustmentChips
    ├── room_repository_test.dart         # MODIFY: assert e.code; add removeRoom tests
    └── http_handlers_test.dart           # MODIFY: add locale + error tests
```

**Responsibility rules:**
- `lib/l10n/*.arb` are the only source of host-UI strings. Never hardcode user-facing strings in screens or widgets.
- `lib/services/web_i18n.dart` is the only source of player-UI strings. Never hardcode them in `assets/web/*` either — the server injects them.
- `RoomError` carries `code` + `message` + `extras`. The English `message` is for logs only; UI/HTTP layers look up the localized string via `code`.
- `settlement.dart` and `models/transfer.dart` carry `adjustmentChips: int?` (an integer count), not a pre-formatted string. UI layers format.

---

## Task 1: Add deps and l10n config

**Files:**
- Modify: `pubspec.yaml`
- Create: `l10n.yaml`

- [ ] **Step 1: Update `pubspec.yaml`**

Apply these three edits to `pubspec.yaml`:

(a) Under `dependencies:` (before the existing closing of that block), add:

```yaml
  flutter_localizations:
    sdk: flutter
  intl: ^0.20.2
  shared_preferences: ^2.3.5
```

(b) Under the `flutter:` section, immediately after `uses-material-design: true`, add a new line:

```yaml
  generate: true
```

(c) Leave the `assets:` block under `flutter:` as-is.

Final `pubspec.yaml` should look exactly like:

```yaml
name: colorup
description: Settle a poker session in seconds.
publish_to: 'none'
version: 0.1.0+1

environment:
  sdk: ^3.6.0
  flutter: ">=3.27.0"

dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  intl: ^0.20.2
  shared_preferences: ^2.3.5
  flutter_riverpod: ^2.6.1
  go_router: ^14.6.2
  shelf: ^1.4.2
  shelf_router: ^1.1.4
  mutex: ^3.1.0
  network_info_plus: ^6.1.1
  qr_flutter: ^4.1.0
  wakelock_plus: ^1.2.10

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0

flutter:
  uses-material-design: true
  generate: true
  assets:
    - assets/web/
```

If `pub` resolves slightly different versions for `intl` or `shared_preferences` (these constraints are upper-bound-loose), accept them. If it fails outright due to incompatibility with another transitive, report BLOCKED with the resolver output.

- [ ] **Step 2: Create `l10n.yaml` at repo root**

```yaml
arb-dir: lib/l10n
template-arb-file: app_en.arb
output-localization-file: app_localizations.dart
output-dir: lib/l10n
synthetic-package: false
nullable-getter: false
```

`synthetic-package: false` writes the generated `AppLocalizations` class into `lib/l10n/` (committed to the repo) instead of a synthetic `package:flutter_gen` (deprecated since Flutter 3.27). All consumers will import `package:colorup/l10n/app_localizations.dart`.

- [ ] **Step 3: Run `flutter pub get`**

Run: `flutter pub get`
Expected: dependencies resolve. Output will mention "Generated 0 localization files" (because the `lib/l10n/` directory does not yet exist). That's fine — Task 5 creates the ARB files.

- [ ] **Step 4: Run `flutter analyze`**

Run: `flutter analyze`
Expected: 0 issues.

- [ ] **Step 5: Commit**

```bash
git add pubspec.yaml pubspec.lock l10n.yaml
git commit -m "chore: add flutter_localizations + shared_preferences, l10n config"
```

---

## Task 2: Refactor `RoomError` to carry `RoomErrorCode` (TDD)

**Files:**
- Modify: `lib/services/room_repository.dart`
- Modify: `lib/services/embedded_server.dart`
- Modify: `lib/screens/host_screen.dart`
- Modify: `test/room_repository_test.dart`
- Modify: `test/http_handlers_test.dart`

This task is atomic — every call site of `RoomError` updates in the same commit.

- [ ] **Step 1: Update `test/room_repository_test.dart` to assert on `code`**

Replace every existing assertion of the form `throwsA(isA<RoomError>())` with one that also checks the code. The existing test bodies stay; only the matchers change.

Replace these specific lines (find by content):

Old:
```dart
expect(() => repo.joinRoom(code: code, name: 'ALICE'), throwsA(isA<RoomError>()));
```
New:
```dart
expect(() => repo.joinRoom(code: code, name: 'ALICE'),
    throwsA(isA<RoomError>().having((e) => e.code, 'code', RoomErrorCode.nameTaken)));
```

Old:
```dart
expect(() => repo.joinRoom(code: '9999', name: 'Alice'), throwsA(isA<RoomError>()));
```
New:
```dart
expect(() => repo.joinRoom(code: '9999', name: 'Alice'),
    throwsA(isA<RoomError>().having((e) => e.code, 'code', RoomErrorCode.roomNotFound)));
```

Old:
```dart
expect(() => repo.joinRoom(code: code, name: 'a' * 50), throwsA(isA<RoomError>()));
```
New:
```dart
expect(() => repo.joinRoom(code: code, name: 'a' * 50),
    throwsA(isA<RoomError>().having((e) => e.code, 'code', RoomErrorCode.nameInvalid)));
```

Old:
```dart
expect(() => repo.settleRoom(code: code), throwsA(isA<RoomError>()));
```
New:
```dart
expect(() => repo.settleRoom(code: code),
    throwsA(isA<RoomError>().having((e) => e.code, 'code', RoomErrorCode.conservationFailed)));
```

- [ ] **Step 2: Run the tests — they will fail to compile**

Run: `flutter test test/room_repository_test.dart`
Expected: compilation errors — `RoomErrorCode` is undefined.

- [ ] **Step 3: Update `lib/services/room_repository.dart`**

Replace the entire file with:

```dart
import 'dart:math';
import 'package:mutex/mutex.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../models/transfer.dart';
import 'room_code.dart';
import 'settlement.dart';

enum RoomErrorCode {
  roomNotFound,
  roomClosed,
  roomAlreadySettled,
  nameInvalid,
  nameTaken,
  playerNotInRoom,
  buyInCountInvalid,
  remainingChipsInvalid,
  codeGenerationFailed,
  notEnoughActivePlayers,
  conservationFailed,
}

class RoomError implements Exception {
  final RoomErrorCode code;
  final String message;
  final Map<String, Object>? extras;

  RoomError(this.code, this.message, {this.extras});

  @override
  String toString() => 'RoomError(${code.name}): $message';
}

class RoomRepository {
  final Map<String, Room> _rooms = {};
  final Mutex _mutex = Mutex();
  final Random _rng;

  RoomRepository({Random? rng}) : _rng = rng ?? Random();

  Room? snapshot(String code) => _rooms[code];

  Future<String> createRoom({
    required int startingAmount,
    required int chipsPerUnit,
    required CurrencySymbol currencySymbol,
    List<dynamic>? chipDenominations,
  }) async {
    if (startingAmount < 1) throw ArgumentError('startingAmount must be ≥1');
    if (chipsPerUnit < 1) throw ArgumentError('chipsPerUnit must be ≥1');

    return _mutex.protect(() async {
      for (var attempt = 0; attempt < 10; attempt++) {
        final code = generateRoomCode(_rng);
        if (_rooms.containsKey(code)) continue;
        _rooms[code] = Room(
          code: code,
          createdAt: DateTime.now(),
          status: RoomStatus.open,
          config: RoomConfig(
            startingAmount: startingAmount,
            chipsPerUnit: chipsPerUnit,
            currencySymbol: currencySymbol,
          ),
          players: [],
        );
        return code;
      }
      throw RoomError(
        RoomErrorCode.codeGenerationFailed,
        'could not generate a unique code',
      );
    });
  }

  Future<void> joinRoom({required String code, required String name}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 24) {
      throw RoomError(RoomErrorCode.nameInvalid, 'name must be 1–24 characters');
    }
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomClosed, 'room is closed');
      }
      final lower = trimmed.toLowerCase();
      if (room.players.any((p) => p.name.toLowerCase() == lower)) {
        throw RoomError(RoomErrorCode.nameTaken, 'name taken');
      }
      room.players.add(Player(name: trimmed, joinedAt: DateTime.now()));
    });
  }

  Future<void> submitPlayer({
    required String code,
    required String name,
    required int buyInCount,
    required int remainingChips,
  }) async {
    if (buyInCount < 1) {
      throw RoomError(RoomErrorCode.buyInCountInvalid, 'buy-in count must be ≥1');
    }
    if (remainingChips < 0) {
      throw RoomError(
        RoomErrorCode.remainingChipsInvalid,
        'remaining chips must be ≥0',
      );
    }
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomClosed, 'room is closed');
      }
      final lower = name.toLowerCase();
      final player = room.players.firstWhere(
        (p) => p.name.toLowerCase() == lower,
        orElse: () => throw RoomError(
          RoomErrorCode.playerNotInRoom,
          'player not in room',
        ),
      );
      player.submission = PlayerSubmission(
        buyInCount: buyInCount,
        remainingChips: remainingChips,
        submittedAt: DateTime.now(),
      );
    });
  }

  Future<void> markAbsent({required String code, required String name}) async {
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomClosed, 'room is closed');
      }
      final lower = name.toLowerCase();
      final player = room.players.firstWhere(
        (p) => p.name.toLowerCase() == lower,
        orElse: () => throw RoomError(
          RoomErrorCode.playerNotInRoom,
          'player not in room',
        ),
      );
      player.submission = PlayerSubmission(
        buyInCount: 0,
        remainingChips: 0,
        submittedAt: DateTime.now(),
        markedAbsent: true,
      );
    });
  }

  Future<SettlementResult> settleRoom({required String code, bool override = false}) async {
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomAlreadySettled, 'room already settled');
      }

      final result = computeSettlement(room, override: override);
      if (result is SettlementErrorConservation) {
        final absDelta = result.delta.abs();
        throw RoomError(
          RoomErrorCode.conservationFailed,
          'off by $absDelta chips',
          extras: {'delta': absDelta},
        );
      }
      if (result is SettlementErrorNotEnoughPlayers) {
        throw RoomError(
          RoomErrorCode.notEnoughActivePlayers,
          'need at least 2 active players',
        );
      }
      final ok = result as SettlementOk;
      room.settlement = Settlement(
        transfers: ok.transfers,
        adjustmentNote: ok.adjustmentNote,
      );
      room.status = RoomStatus.settled;
      return result;
    });
  }
}
```

Note: this still uses the old `Settlement(transfers:, adjustmentNote:)` constructor — Task 3 swaps that.

- [ ] **Step 4: Update `lib/services/embedded_server.dart` — pass `code` through**

In the `_handleJson` helper (currently near the bottom of the file), find:

```dart
  Future<Response> _handleJson(Request req, Future<Map<String, dynamic>> Function(Map<String, dynamic>) fn) async {
    try {
      final body = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
      return _json(await fn(body));
    } on RoomError catch (e) {
      return _json({'ok': false, 'error': e.message}, 400);
    } catch (e) {
      return _json({'ok': false, 'error': 'bad request'}, 400);
    }
  }
```

Replace the `RoomError` catch block to include the code:

```dart
  Future<Response> _handleJson(Request req, Future<Map<String, dynamic>> Function(Map<String, dynamic>) fn) async {
    try {
      final body = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
      return _json(await fn(body));
    } on RoomError catch (e) {
      return _json({'ok': false, 'code': e.code.name, 'error': e.message}, 400);
    } catch (e) {
      return _json({'ok': false, 'error': 'bad request'}, 400);
    }
  }
```

(Task 12 will replace `e.message` with a localized string. For now keep English.)

Also find the `/r/<code>/status` handler block and locate this line:

```dart
      if (room == null) return _json({'ok': false, 'error': 'room not found'}, 404);
```

Leave it as-is. (It's not a RoomError path — it's a synchronous 404 for a non-existent room, no localization needed in this task.)

- [ ] **Step 5: Update `lib/screens/host_screen.dart` — dispatch on code**

Find the `_settle` method:

```dart
  Future<void> _settle({bool override = false}) async {
    final code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    try {
      await ref.read(roomRepositoryProvider).settleRoom(code: code, override: override);
      ref.read(hostSessionProvider.notifier).bump();
      if (mounted) context.go('/result');
    } on RoomError catch (e) {
      if (!mounted) return;
      if (e.message.startsWith('off by')) {
        _showOverridePrompt(e.message);
      } else {
        setState(() => error = e.message);
      }
    }
  }
```

Replace the `on RoomError catch (e)` block:

```dart
    } on RoomError catch (e) {
      if (!mounted) return;
      if (e.code == RoomErrorCode.conservationFailed) {
        final delta = e.extras?['delta'] as int? ?? 0;
        _showOverridePrompt(delta);
      } else {
        setState(() => error = e.message);
      }
    }
```

Now find `_showOverridePrompt`:

```dart
  void _showOverridePrompt(String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(message),
        ...
```

Change its signature from `String message` to `int delta` and rebuild the title from the delta. Replace the whole method with:

```dart
  void _showOverridePrompt(int delta) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Off by $delta chips'),
        content: const Text('Usually means a small recount error. Override and proceed? (Only works if off by <5 chips.)'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _settle(override: true);
            },
            child: const Text('Override'),
          ),
        ],
      ),
    );
  }
```

(Strings will be localized in Task 9.)

- [ ] **Step 6: Run the test suite**

Run: `flutter test`
Expected: all 23 tests pass.

- [ ] **Step 7: Run `flutter analyze`**

Run: `flutter analyze`
Expected: 0 issues.

- [ ] **Step 8: Commit**

```bash
git add lib/services/room_repository.dart lib/services/embedded_server.dart lib/screens/host_screen.dart test/room_repository_test.dart
git commit -m "refactor: RoomError carries RoomErrorCode + extras for typed dispatch"
```

---

## Task 3: Refactor adjustment note → adjustment chips (TDD)

**Files:**
- Modify: `lib/services/settlement.dart`
- Modify: `lib/models/transfer.dart`
- Modify: `lib/services/room_repository.dart`
- Modify: `lib/services/embedded_server.dart`
- Modify: `lib/screens/host_result_screen.dart`
- Modify: `test/settlement_test.dart`

The data type for "adjustment" travels through: `SettlementOk.adjustmentNote` (service) → `Settlement.adjustmentNote` (model) → `_resultViewModel` JSON / `HostResultScreen` widget. All three drop the pre-formatted string and use an integer instead.

- [ ] **Step 1: Update `test/settlement_test.dart`**

Find:

```dart
    test('accepts override when delta < threshold', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1500, absent: false),
        (name: 'B', buyIns: 1, remaining: 497, absent: false), // off by 3
      ]);
      final result = computeSettlement(r, override: true) as SettlementOk;
      expect(result.adjustmentNote, contains('3-chip'));
    });
```

Replace the last `expect` line with:

```dart
      expect(result.adjustmentChips, 3);
```

No other tests reference `adjustmentNote`.

- [ ] **Step 2: Run tests to verify compile failure**

Run: `flutter test test/settlement_test.dart`
Expected: compile error — `adjustmentChips` is undefined on `SettlementOk`.

- [ ] **Step 3: Update `lib/services/settlement.dart`**

Find:

```dart
class SettlementOk extends SettlementResult {
  final List<Transfer> transfers;
  final String? adjustmentNote;
  SettlementOk(this.transfers, [this.adjustmentNote]);
}
```

Replace with:

```dart
class SettlementOk extends SettlementResult {
  final List<Transfer> transfers;
  final int? adjustmentChips;
  SettlementOk(this.transfers, [this.adjustmentChips]);
}
```

Find:

```dart
  String? adjustmentNote;
  final remaining = {for (final p in active) p.name: p.submission!.remainingChips.toDouble()};
```

Replace with:

```dart
  int? adjustmentChips;
  final remaining = {for (final p in active) p.name: p.submission!.remainingChips.toDouble()};
```

Find:

```dart
    adjustmentNote = 'Settled with a ${delta.abs()}-chip recount adjustment';
```

Replace with:

```dart
    adjustmentChips = delta.abs();
```

Find:

```dart
  return SettlementOk(transfers, adjustmentNote);
```

Replace with:

```dart
  return SettlementOk(transfers, adjustmentChips);
```

- [ ] **Step 4: Update `lib/models/transfer.dart`**

Find:

```dart
class Settlement {
  final List<Transfer> transfers;
  final String? adjustmentNote;
  const Settlement({required this.transfers, this.adjustmentNote});

  Map<String, dynamic> toJson() => {
        'transfers': transfers.map((t) => t.toJson()).toList(),
        if (adjustmentNote != null) 'adjustmentNote': adjustmentNote,
      };
}
```

Replace with:

```dart
class Settlement {
  final List<Transfer> transfers;
  final int? adjustmentChips;
  const Settlement({required this.transfers, this.adjustmentChips});

  Map<String, dynamic> toJson() => {
        'transfers': transfers.map((t) => t.toJson()).toList(),
        if (adjustmentChips != null) 'adjustmentChips': adjustmentChips,
      };
}
```

- [ ] **Step 5: Update `lib/services/room_repository.dart`**

Find:

```dart
      room.settlement = Settlement(
        transfers: ok.transfers,
        adjustmentNote: ok.adjustmentNote,
      );
```

Replace with:

```dart
      room.settlement = Settlement(
        transfers: ok.transfers,
        adjustmentChips: ok.adjustmentChips,
      );
```

- [ ] **Step 6: Update `lib/services/embedded_server.dart`**

Find the `_resultViewModel` method's return block (near the bottom of the file):

```dart
    return {
      'code': room.code,
      'symbol': room.config.currencySymbol.glyph,
      'startingAmount': room.config.startingAmount,
      'chipsPerUnit': room.config.chipsPerUnit,
      'adjustmentNote': room.settlement?.adjustmentNote,
      'cards': cards,
    };
```

Replace with:

```dart
    return {
      'code': room.code,
      'symbol': room.config.currencySymbol.glyph,
      'startingAmount': room.config.startingAmount,
      'chipsPerUnit': room.config.chipsPerUnit,
      'adjustmentChips': room.settlement?.adjustmentChips,
      'cards': cards,
    };
```

- [ ] **Step 7: Update `lib/screens/host_result_screen.dart`**

Find these two references to `adjustmentNote`:

```dart
    final textBuf = StringBuffer('ColorUp · room ${room.code}\n');
    if (room.settlement!.adjustmentNote != null) textBuf.writeln(room.settlement!.adjustmentNote);
```

Replace with (still English; Task 10 localizes):

```dart
    final textBuf = StringBuffer('ColorUp · room ${room.code}\n');
    if (room.settlement!.adjustmentChips != null) {
      textBuf.writeln('Settled with a ${room.settlement!.adjustmentChips}-chip recount adjustment');
    }
```

And find:

```dart
            if (room.settlement!.adjustmentNote != null) ...[
              const SizedBox(height: 4),
              Text(room.settlement!.adjustmentNote!, style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.white60, fontSize: 12)),
            ],
```

Replace with:

```dart
            if (room.settlement!.adjustmentChips != null) ...[
              const SizedBox(height: 4),
              Text(
                'Settled with a ${room.settlement!.adjustmentChips}-chip recount adjustment',
                style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.white60, fontSize: 12),
              ),
            ],
```

- [ ] **Step 8: Run full test suite**

Run: `flutter test`
Expected: all 23 tests pass.

- [ ] **Step 9: Run analyze**

Run: `flutter analyze`
Expected: 0 issues.

- [ ] **Step 10: Commit**

```bash
git add lib/services/settlement.dart lib/services/room_repository.dart lib/services/embedded_server.dart lib/screens/host_result_screen.dart lib/models/transfer.dart test/settlement_test.dart
git commit -m "refactor: adjustmentNote (String) -> adjustmentChips (int) end-to-end"
```

---

## Task 4: Add `removeRoom` to the repository (TDD)

**Files:**
- Modify: `lib/services/room_repository.dart`
- Modify: `test/room_repository_test.dart`

- [ ] **Step 1: Add tests**

In `test/room_repository_test.dart`, append a new group inside the existing `void main()` block — after the last existing group's closing `});` and before the final closing `}` of `main`:

```dart
  group('removeRoom', () {
    test('removes a known room', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      expect(repo.snapshot(code), isNotNull);
      await repo.removeRoom(code);
      expect(repo.snapshot(code), isNull);
    });

    test('is a no-op for unknown code', () async {
      await repo.removeRoom('9999'); // must not throw
      expect(repo.snapshot('9999'), isNull);
    });

    test('removes a room even when it has players', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      await repo.joinRoom(code: code, name: 'Alice');
      await repo.removeRoom(code);
      expect(repo.snapshot(code), isNull);
    });
  });
```

- [ ] **Step 2: Run tests, watch them fail**

Run: `flutter test test/room_repository_test.dart`
Expected: 3 new tests fail compile — `removeRoom` undefined on `RoomRepository`.

- [ ] **Step 3: Add `removeRoom` to `lib/services/room_repository.dart`**

Inside the `RoomRepository` class, after the `settleRoom` method's closing `}`, add:

```dart
  Future<void> removeRoom(String code) async {
    return _mutex.protect(() async {
      _rooms.remove(code);
    });
  }
```

- [ ] **Step 4: Run tests**

Run: `flutter test test/room_repository_test.dart`
Expected: all repository tests pass (13 total, was 10 — 3 new).

Run: `flutter test`
Expected: 26 tests pass.

- [ ] **Step 5: Run analyze**

Run: `flutter analyze`
Expected: 0 issues.

- [ ] **Step 6: Commit**

```bash
git add lib/services/room_repository.dart test/room_repository_test.dart
git commit -m "feat: RoomRepository.removeRoom for leave-room flow"
```

---

## Task 5: Create ARB files and generate `AppLocalizations`

**Files:**
- Create: `lib/l10n/app_en.arb`
- Create: `lib/l10n/app_zh.arb`

- [ ] **Step 1: Create `lib/l10n/app_en.arb`**

```json
{
  "@@locale": "en",
  "appTitle": "ColorUp",
  "landingSubtitle": "Settle a poker session in seconds.",
  "createRoomHeader": "Create a room",
  "fieldChipsPerBuyIn": "Chips per buy-in",
  "fieldChipsPerUnit": "Chips per 1 unit of money",
  "fieldCurrency": "Currency",
  "buttonCreateRoom": "Create room",
  "buttonCreating": "Creating…",
  "labelRoomCode": "ROOM CODE",
  "buttonCopyJoinLink": "Copy join link",
  "labelConfig": "CONFIG",
  "rosterTitle": "Roster ({count})",
  "@rosterTitle": {
    "placeholders": {
      "count": {"type": "int"}
    }
  },
  "buttonRefresh": "Refresh",
  "rosterEmpty": "No players yet. Share the code.",
  "playerStatusWaiting": "waiting on submission",
  "playerStatusAbsent": "marked absent",
  "playerStatusSubmitted": "{buyIns} buy-ins · {chips} chips",
  "@playerStatusSubmitted": {
    "placeholders": {
      "buyIns": {"type": "int"},
      "chips": {"type": "int"}
    }
  },
  "buttonAbsent": "Absent",
  "buttonSettle": "Settle",
  "settleHelpReady": "Verifies chip totals, then computes who pays whom.",
  "settleHelpWaiting": "Waiting for ≥2 submissions.",
  "errorNoActiveRoom": "No active room",
  "errorNoWifi": "Connect to WiFi to host a room.",
  "dialogOverrideBody": "Usually means a small recount error. Override and proceed? (Only works if off by <5 chips.)",
  "buttonCancel": "Cancel",
  "buttonOverride": "Override",
  "dialogDiscardTitle": "Discard this room?",
  "dialogDiscardBody": "Players will lose access.",
  "buttonDiscard": "Discard",
  "configSummary": "{chips} chips per buy-in · {ratio} chips = 1{symbol}",
  "@configSummary": {
    "placeholders": {
      "chips": {"type": "int"},
      "ratio": {"type": "int"},
      "symbol": {"type": "String"}
    }
  },
  "resultAppBar": "Settlement",
  "resultRoomLabel": "Room {code}",
  "@resultRoomLabel": {
    "placeholders": {
      "code": {"type": "String"}
    }
  },
  "adjustmentNote": "Settled with a {chips}-chip recount adjustment",
  "@adjustmentNote": {
    "placeholders": {
      "chips": {"type": "int"}
    }
  },
  "labelReceives": "RECEIVES",
  "labelPays": "PAYS",
  "labelEven": "Even.",
  "buttonCopyAsText": "Copy as text",
  "clipboardHeader": "ColorUp · room {code}",
  "@clipboardHeader": {
    "placeholders": {
      "code": {"type": "String"}
    }
  },
  "clipboardReceivesLine": "  receives {amount} from {from}",
  "@clipboardReceivesLine": {
    "placeholders": {
      "amount": {"type": "String"},
      "from": {"type": "String"}
    }
  },
  "clipboardPaysLine": "  pays {amount} to {to}",
  "@clipboardPaysLine": {
    "placeholders": {
      "amount": {"type": "String"},
      "to": {"type": "String"}
    }
  },
  "languagePickerTitle": "Language",
  "languageSystem": "System",
  "languageEnglish": "English",
  "languageChinese": "中文",
  "roomErrorRoomNotFound": "Room not found",
  "roomErrorRoomClosed": "Room is closed",
  "roomErrorRoomAlreadySettled": "Room already settled",
  "roomErrorNameInvalid": "Name must be 1–24 characters",
  "roomErrorNameTaken": "Name taken",
  "roomErrorPlayerNotInRoom": "Player not in room",
  "roomErrorBuyInCountInvalid": "Buy-in count must be at least 1",
  "roomErrorRemainingChipsInvalid": "Remaining chips can't be negative",
  "roomErrorCodeGenerationFailed": "Could not generate a room code, please try again",
  "roomErrorNotEnoughActivePlayers": "Need at least 2 active players",
  "roomErrorConservationFailed": "Off by {delta} chips",
  "@roomErrorConservationFailed": {
    "placeholders": {
      "delta": {"type": "int"}
    }
  }
}
```

- [ ] **Step 2: Create `lib/l10n/app_zh.arb`**

```json
{
  "@@locale": "zh",
  "appTitle": "ColorUp",
  "landingSubtitle": "几秒钟搞定扑克结算。",
  "createRoomHeader": "创建房间",
  "fieldChipsPerBuyIn": "每次买入筹码",
  "fieldChipsPerUnit": "每 1 元货币对应筹码",
  "fieldCurrency": "货币",
  "buttonCreateRoom": "创建房间",
  "buttonCreating": "创建中…",
  "labelRoomCode": "房间号",
  "buttonCopyJoinLink": "复制加入链接",
  "labelConfig": "配置",
  "rosterTitle": "玩家 ({count})",
  "buttonRefresh": "刷新",
  "rosterEmpty": "还没有玩家加入。分享房间号吧。",
  "playerStatusWaiting": "等待提交",
  "playerStatusAbsent": "已标记缺席",
  "playerStatusSubmitted": "{buyIns} 次买入 · {chips} 筹码",
  "buttonAbsent": "缺席",
  "buttonSettle": "结算",
  "settleHelpReady": "核对筹码总数,然后计算转账方案。",
  "settleHelpWaiting": "等待 ≥2 名玩家提交。",
  "errorNoActiveRoom": "没有活跃房间",
  "errorNoWifi": "请连接 WiFi 后再开房。",
  "dialogOverrideBody": "通常是因为复盘时算错了。是否忽略并继续?(仅在偏差小于 5 筹码时生效。)",
  "buttonCancel": "取消",
  "buttonOverride": "忽略并继续",
  "dialogDiscardTitle": "放弃此房间?",
  "dialogDiscardBody": "玩家将无法访问。",
  "buttonDiscard": "放弃",
  "configSummary": "每次买入 {chips} 筹码 · {ratio} 筹码 = 1{symbol}",
  "resultAppBar": "结算结果",
  "resultRoomLabel": "房间 {code}",
  "adjustmentNote": "已按 {chips} 筹码差额调整结算",
  "labelReceives": "收到",
  "labelPays": "支付",
  "labelEven": "持平。",
  "buttonCopyAsText": "复制为文本",
  "clipboardHeader": "ColorUp · 房间 {code}",
  "clipboardReceivesLine": "  收到 {amount},来自 {from}",
  "clipboardPaysLine": "  支付 {amount},给 {to}",
  "languagePickerTitle": "语言",
  "languageSystem": "跟随系统",
  "languageEnglish": "English",
  "languageChinese": "中文",
  "roomErrorRoomNotFound": "找不到房间",
  "roomErrorRoomClosed": "房间已关闭",
  "roomErrorRoomAlreadySettled": "房间已结算",
  "roomErrorNameInvalid": "名字需为 1–24 个字符",
  "roomErrorNameTaken": "名字已被占用",
  "roomErrorPlayerNotInRoom": "玩家不在房间中",
  "roomErrorBuyInCountInvalid": "买入次数至少为 1",
  "roomErrorRemainingChipsInvalid": "剩余筹码不能为负",
  "roomErrorCodeGenerationFailed": "无法生成房间号,请重试",
  "roomErrorNotEnoughActivePlayers": "至少需要 2 名活跃玩家",
  "roomErrorConservationFailed": "相差 {delta} 筹码"
}
```

- [ ] **Step 3: Trigger l10n generation**

Run: `flutter pub get`
Expected: output mentions generating localizations. The generated files appear at `lib/l10n/app_localizations.dart` plus per-locale subclasses (`app_localizations_en.dart`, `app_localizations_zh.dart`) — commit them to the repo. Future `pub get` calls regenerate them; the diff stays clean as long as the ARB files match.

- [ ] **Step 4: Run analyze (no Dart consumers yet, so this only validates the ARBs)**

Run: `flutter analyze`
Expected: 0 issues.

- [ ] **Step 5: Run tests**

Run: `flutter test`
Expected: 26 tests pass.

- [ ] **Step 6: Commit (including generated files)**

```bash
git add lib/l10n/
git commit -m "feat: ARB files for en + zh + generated AppLocalizations"
```

---

## Task 6: Locale provider + wire localizations in `MaterialApp`

**Files:**
- Create: `lib/providers/locale_provider.dart`
- Modify: `lib/main.dart`
- Modify: `lib/app.dart`

- [ ] **Step 1: Create `lib/providers/locale_provider.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocaleNotifier extends StateNotifier<Locale?> {
  static const _key = 'colorup.locale';
  final SharedPreferences _prefs;

  LocaleNotifier(this._prefs) : super(_load(_prefs));

  static Locale? _load(SharedPreferences prefs) {
    final code = prefs.getString(_key);
    if (code == null) return null;
    return Locale(code);
  }

  Future<void> setOverride(Locale? locale) async {
    state = locale;
    if (locale == null) {
      await _prefs.remove(_key);
    } else {
      await _prefs.setString(_key, locale.languageCode);
    }
  }
}

final localeProvider = StateNotifierProvider<LocaleNotifier, Locale?>((ref) {
  throw UnimplementedError('localeProvider must be overridden in main()');
});
```

- [ ] **Step 2: Update `lib/main.dart`**

Replace the entire file with:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'providers/locale_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        localeProvider.overrideWith((_) => LocaleNotifier(prefs)),
      ],
      child: const ColorUpApp(),
    ),
  );
}
```

- [ ] **Step 3: Update `lib/app.dart`**

Replace the entire file with:

```dart
import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/locale_provider.dart';
import 'router.dart';

class ColorUpApp extends ConsumerWidget {
  const ColorUpApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeProvider);
    return MaterialApp.router(
      title: 'ColorUp',
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0B0D10),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF59E0B),
          onPrimary: Colors.black,
          surface: Color(0xFF161A1F),
        ),
        textTheme: const TextTheme().apply(
          bodyColor: const Color(0xFFE7EAEE),
          displayColor: const Color(0xFFE7EAEE),
        ),
      ),
      routerConfig: router,
    );
  }
}
```

- [ ] **Step 4: Run analyze**

Run: `flutter analyze`
Expected: 0 issues.

- [ ] **Step 5: Run tests**

Run: `flutter test`
Expected: 26 tests pass.

- [ ] **Step 6: Commit**

```bash
git add lib/providers/locale_provider.dart lib/main.dart lib/app.dart
git commit -m "feat: LocaleNotifier provider + wire AppLocalizations in MaterialApp"
```

---

## Task 7: Language picker widget

**Files:**
- Create: `lib/widgets/language_picker_button.dart`

- [ ] **Step 1: Create the widget**

```dart
import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/locale_provider.dart';

class LanguagePickerButton extends ConsumerWidget {
  const LanguagePickerButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      icon: const Icon(Icons.language),
      tooltip: AppLocalizations.of(context).languagePickerTitle,
      onPressed: () => _showPicker(context, ref),
    );
  }

  Future<void> _showPicker(BuildContext context, WidgetRef ref) async {
    final current = ref.read(localeProvider);
    final t = AppLocalizations.of(context);
    final picked = await showModalBottomSheet<_PickerResult>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(t.languagePickerTitle, style: Theme.of(ctx).textTheme.titleMedium),
            ),
            RadioListTile<_PickerResult>(
              title: Text(t.languageSystem),
              value: const _PickerResult(null),
              groupValue: _PickerResult(current),
              onChanged: (v) => Navigator.of(ctx).pop(v),
            ),
            RadioListTile<_PickerResult>(
              title: Text(t.languageEnglish),
              value: const _PickerResult(Locale('en')),
              groupValue: _PickerResult(current),
              onChanged: (v) => Navigator.of(ctx).pop(v),
            ),
            RadioListTile<_PickerResult>(
              title: Text(t.languageChinese),
              value: const _PickerResult(Locale('zh')),
              groupValue: _PickerResult(current),
              onChanged: (v) => Navigator.of(ctx).pop(v),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) {
      await ref.read(localeProvider.notifier).setOverride(picked.locale);
    }
  }
}

class _PickerResult {
  final Locale? locale;
  const _PickerResult(this.locale);

  @override
  bool operator ==(Object other) =>
      other is _PickerResult && other.locale?.languageCode == locale?.languageCode;
  @override
  int get hashCode => locale?.languageCode.hashCode ?? 0;
}
```

- [ ] **Step 2: Run analyze**

Run: `flutter analyze`
Expected: 0 issues. (The widget is unused so far, but the import graph is valid.)

- [ ] **Step 3: Run tests**

Run: `flutter test`
Expected: 26 pass.

- [ ] **Step 4: Commit**

```bash
git add lib/widgets/language_picker_button.dart
git commit -m "feat: language picker button with system/en/zh radio options"
```

---

## Task 8: Localize landing screen

**Files:**
- Modify: `lib/screens/landing_screen.dart`

- [ ] **Step 1: Replace `lib/screens/landing_screen.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../widgets/labeled_field.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';

class LandingScreen extends ConsumerStatefulWidget {
  const LandingScreen({super.key});
  @override
  ConsumerState<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends ConsumerState<LandingScreen> {
  final startingAmount = TextEditingController(text: '1000');
  final chipsPerUnit = TextEditingController(text: '50');
  CurrencySymbol currency = CurrencySymbol.dollar;
  String? error;
  bool creating = false;

  @override
  void dispose() {
    startingAmount.dispose();
    chipsPerUnit.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    setState(() {
      error = null;
      creating = true;
    });
    try {
      final repo = ref.read(roomRepositoryProvider);
      final code = await repo.createRoom(
        startingAmount: int.parse(startingAmount.text),
        chipsPerUnit: int.parse(chipsPerUnit.text),
        currencySymbol: currency,
      );

      final server = ref.read(embeddedServerProvider);
      if (server.port == null) await server.start();

      ref.read(hostSessionProvider.notifier).setCode(code);
      if (mounted) context.go('/room');
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: const [LanguagePickerButton()],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ListView(
            children: [
              const SizedBox(height: 12),
              Text(t.appTitle, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(t.landingSubtitle, style: const TextStyle(color: Colors.white54)),
              const SizedBox(height: 28),
              Text(t.createRoomHeader, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              const SizedBox(height: 12),
              LabeledField(label: t.fieldChipsPerBuyIn, controller: startingAmount, numeric: true),
              LabeledField(label: t.fieldChipsPerUnit, controller: chipsPerUnit, numeric: true),
              Text(t.fieldCurrency, style: const TextStyle(fontSize: 12, color: Colors.white54)),
              const SizedBox(height: 4),
              DropdownButtonFormField<CurrencySymbol>(
                initialValue: currency,
                items: CurrencySymbol.values
                    .map((c) => DropdownMenuItem(value: c, child: Text(c.glyph)))
                    .toList(),
                onChanged: (v) => setState(() => currency = v!),
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: creating ? t.buttonCreating : t.buttonCreateRoom,
                onPressed: creating ? null : _create,
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 2: Run analyze + tests**

Run: `flutter analyze && flutter test`
Expected: 0 issues, 26 tests pass.

- [ ] **Step 3: Commit**

```bash
git add lib/screens/landing_screen.dart
git commit -m "feat: localize landing screen + add language picker in app bar"
```

---

## Task 9: Localize host screen + add back button + error-code dispatch

**Files:**
- Modify: `lib/screens/host_screen.dart`

This task does three things atomically because they all live in the same file: (a) localize all strings, (b) add the back button + leave-room dialog, (c) finish the error-code dispatch started in Task 2 (which left `_showOverridePrompt`'s dialog body in English).

- [ ] **Step 1: Add a `_localizedRoomError` helper file-private**

This is a switch over `RoomErrorCode` that returns the right `AppLocalizations` string.

Add at the top of `lib/screens/host_screen.dart` (after the existing imports), but place the helper as a top-level function:

```dart
String _localizedRoomError(AppLocalizations t, RoomError e) {
  switch (e.code) {
    case RoomErrorCode.roomNotFound:
      return t.roomErrorRoomNotFound;
    case RoomErrorCode.roomClosed:
      return t.roomErrorRoomClosed;
    case RoomErrorCode.roomAlreadySettled:
      return t.roomErrorRoomAlreadySettled;
    case RoomErrorCode.nameInvalid:
      return t.roomErrorNameInvalid;
    case RoomErrorCode.nameTaken:
      return t.roomErrorNameTaken;
    case RoomErrorCode.playerNotInRoom:
      return t.roomErrorPlayerNotInRoom;
    case RoomErrorCode.buyInCountInvalid:
      return t.roomErrorBuyInCountInvalid;
    case RoomErrorCode.remainingChipsInvalid:
      return t.roomErrorRemainingChipsInvalid;
    case RoomErrorCode.codeGenerationFailed:
      return t.roomErrorCodeGenerationFailed;
    case RoomErrorCode.notEnoughActivePlayers:
      return t.roomErrorNotEnoughActivePlayers;
    case RoomErrorCode.conservationFailed:
      final delta = e.extras?['delta'] as int? ?? 0;
      return t.roomErrorConservationFailed(delta);
  }
}
```

(Place this helper above the `HostScreen` class.)

- [ ] **Step 2: Replace `lib/screens/host_screen.dart` entirely**

```dart
import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../format.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/room_repository.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';
import '../widgets/room_code_display.dart';

String _localizedRoomError(AppLocalizations t, RoomError e) {
  switch (e.code) {
    case RoomErrorCode.roomNotFound:
      return t.roomErrorRoomNotFound;
    case RoomErrorCode.roomClosed:
      return t.roomErrorRoomClosed;
    case RoomErrorCode.roomAlreadySettled:
      return t.roomErrorRoomAlreadySettled;
    case RoomErrorCode.nameInvalid:
      return t.roomErrorNameInvalid;
    case RoomErrorCode.nameTaken:
      return t.roomErrorNameTaken;
    case RoomErrorCode.playerNotInRoom:
      return t.roomErrorPlayerNotInRoom;
    case RoomErrorCode.buyInCountInvalid:
      return t.roomErrorBuyInCountInvalid;
    case RoomErrorCode.remainingChipsInvalid:
      return t.roomErrorRemainingChipsInvalid;
    case RoomErrorCode.codeGenerationFailed:
      return t.roomErrorCodeGenerationFailed;
    case RoomErrorCode.notEnoughActivePlayers:
      return t.roomErrorNotEnoughActivePlayers;
    case RoomErrorCode.conservationFailed:
      final delta = e.extras?['delta'] as int? ?? 0;
      return t.roomErrorConservationFailed(delta);
  }
}

class HostScreen extends ConsumerStatefulWidget {
  const HostScreen({super.key});
  @override
  ConsumerState<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends ConsumerState<HostScreen> {
  String? joinUrl;
  String? error;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    Future.microtask(_resolveJoinUrl);
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _resolveJoinUrl() async {
    final code = ref.read(hostSessionProvider).code;
    final port = ref.read(embeddedServerProvider).port;
    if (code == null || port == null) return;
    final ip = await ref.read(networkInfoProvider).getLanIp();
    if (!mounted) return;
    if (ip == null) {
      setState(() => error = AppLocalizations.of(context).errorNoWifi);
      return;
    }
    setState(() => joinUrl = 'http://$ip:$port/r/$code');
  }

  Future<void> _settle({bool override = false}) async {
    final code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    try {
      await ref.read(roomRepositoryProvider).settleRoom(code: code, override: override);
      ref.read(hostSessionProvider.notifier).bump();
      if (mounted) context.go('/result');
    } on RoomError catch (e) {
      if (!mounted) return;
      if (e.code == RoomErrorCode.conservationFailed) {
        final delta = e.extras?['delta'] as int? ?? 0;
        _showOverridePrompt(delta);
      } else {
        setState(() => error = _localizedRoomError(AppLocalizations.of(context), e));
      }
    }
  }

  void _showOverridePrompt(int delta) {
    final t = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.roomErrorConservationFailed(delta)),
        content: Text(t.dialogOverrideBody),
        actions: [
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

  Future<void> _markAbsent(String name) async {
    final code = ref.read(hostSessionProvider).code!;
    await ref.read(roomRepositoryProvider).markAbsent(code: code, name: name);
    ref.read(hostSessionProvider.notifier).bump();
  }

  Future<void> _leaveRoom() async {
    final t = AppLocalizations.of(context);
    final room = ref.read(currentRoomProvider);
    final hasPlayers = (room?.players.isNotEmpty ?? false);
    var confirmed = !hasPlayers;
    if (hasPlayers) {
      final result = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(t.dialogDiscardTitle),
          content: Text(t.dialogDiscardBody),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.buttonCancel)),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(t.buttonDiscard)),
          ],
        ),
      );
      confirmed = result == true;
    }
    if (!confirmed || !mounted) return;
    final code = ref.read(hostSessionProvider).code;
    if (code != null) {
      await ref.read(roomRepositoryProvider).removeRoom(code);
    }
    ref.read(hostSessionProvider.notifier).clear();
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final room = ref.watch(currentRoomProvider);
    if (room == null) return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));

    final activeSubmissions = room.players
        .where((p) => p.submission != null && !p.submission!.markedAbsent)
        .length;
    final canSettle = activeSubmissions >= 2;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.appTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _leaveRoom,
        ),
        actions: const [LanguagePickerButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (joinUrl != null)
              RoomCodeDisplay(code: room.code, joinUrl: joinUrl!)
            else if (error != null)
              Text(error!, style: const TextStyle(color: Colors.redAccent))
            else
              const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 16),
            _ConfigSummary(room: room),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(t.rosterTitle(room.players.length),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                ),
                TextButton(
                  onPressed: () => ref.read(hostSessionProvider.notifier).bump(),
                  child: Text(t.buttonRefresh),
                ),
              ],
            ),
            if (room.players.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(t.rosterEmpty, style: const TextStyle(color: Colors.white54)),
              )
            else
              ...room.players.map((p) => _PlayerRow(
                    player: p,
                    room: room,
                    onMarkAbsent: () => _markAbsent(p.name),
                  )),
            const SizedBox(height: 16),
            PrimaryButton(label: t.buttonSettle, onPressed: canSettle ? _settle : null),
            const SizedBox(height: 4),
            Text(
              canSettle ? t.settleHelpReady : t.settleHelpWaiting,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfigSummary extends StatelessWidget {
  final Room room;
  const _ConfigSummary({required this.room});
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.labelConfig,
              style: const TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text(t.configSummary(
            room.config.startingAmount,
            room.config.chipsPerUnit,
            room.config.currencySymbol.glyph,
          )),
        ],
      ),
    );
  }
}

class _PlayerRow extends StatelessWidget {
  final Player player;
  final Room room;
  final VoidCallback onMarkAbsent;
  const _PlayerRow({required this.player, required this.room, required this.onMarkAbsent});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final s = player.submission;
    String status;
    double? net;
    if (s == null) {
      status = t.playerStatusWaiting;
    } else if (s.markedAbsent) {
      status = t.playerStatusAbsent;
    } else {
      status = t.playerStatusSubmitted(s.buyInCount, s.remainingChips);
      final chipsIn = s.buyInCount * room.config.startingAmount;
      net = (s.remainingChips - chipsIn) / room.config.chipsPerUnit;
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                Text(status, style: const TextStyle(fontSize: 12, color: Colors.white54)),
              ],
            ),
          ),
          if (net != null)
            Text(formatSigned(net, room.config.currencySymbol),
                style: const TextStyle(fontFamily: 'Menlo')),
          if (s == null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onMarkAbsent,
              child: Text(t.buttonAbsent, style: const TextStyle(fontSize: 12)),
            ),
          ],
        ],
      ),
    );
  }
}
```

- [ ] **Step 3: Run analyze + tests**

Run: `flutter analyze && flutter test`
Expected: 0 issues, 26 tests pass.

- [ ] **Step 4: Commit**

```bash
git add lib/screens/host_screen.dart
git commit -m "feat: localize host screen, add back button + leave flow, dispatch on RoomErrorCode"
```

---

## Task 10: Localize host result screen

**Files:**
- Modify: `lib/screens/host_result_screen.dart`

- [ ] **Step 1: Replace `lib/screens/host_result_screen.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../format.dart';
import '../models/room.dart';
import '../models/transfer.dart';
import '../providers/app_providers.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/player_card.dart';

class HostResultScreen extends ConsumerWidget {
  const HostResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final room = ref.watch(currentRoomProvider);
    if (room == null || room.settlement == null) {
      return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));
    }

    final symbol = room.config.currencySymbol;
    final transfers = room.settlement!.transfers;
    final active = room.players
        .where((p) => p.submission != null && !p.submission!.markedAbsent)
        .toList();
    final cards = active.map((p) {
      final chipsIn = p.submission!.buyInCount * room.config.startingAmount;
      final net = ((p.submission!.remainingChips - chipsIn) / room.config.chipsPerUnit * 100).round() / 100;
      return _CardData(
        name: p.name,
        netMoney: net,
        paying: transfers.where((tx) => tx.from == p.name).toList(),
        receiving: transfers.where((tx) => tx.to == p.name).toList(),
      );
    }).toList()
      ..sort((a, b) => b.netMoney.compareTo(a.netMoney));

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

class _CardData {
  final String name;
  final double netMoney;
  final List<Transfer> paying;
  final List<Transfer> receiving;
  _CardData({
    required this.name,
    required this.netMoney,
    required this.paying,
    required this.receiving,
  });
}
```

Also update `lib/widgets/player_card.dart` — its hardcoded "RECEIVES", "PAYS", "Even." strings need localization too. Replace the file:

```dart
import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../models/transfer.dart';

class PlayerCard extends StatelessWidget {
  final String name;
  final double netMoney;
  final CurrencySymbol symbol;
  final List<Transfer> paying;
  final List<Transfer> receiving;

  const PlayerCard({
    super.key,
    required this.name,
    required this.netMoney,
    required this.symbol,
    required this.paying,
    required this.receiving,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final color = netMoney > 0
        ? Colors.greenAccent
        : netMoney < 0
            ? Colors.redAccent
            : Colors.white54;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              ),
              Text(formatSigned(netMoney, symbol),
                  style: TextStyle(fontFamily: 'Menlo', color: color)),
            ],
          ),
          if (receiving.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(t.labelReceives,
                style: const TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
            const SizedBox(height: 4),
            ...receiving.map((tx) => _row(tx.from, formatMoney(tx.amount, symbol))),
          ],
          if (paying.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(t.labelPays,
                style: const TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
            const SizedBox(height: 4),
            ...paying.map((tx) => _row(tx.to, formatMoney(tx.amount, symbol))),
          ],
          if (netMoney == 0 && receiving.isEmpty && paying.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(t.labelEven, style: const TextStyle(color: Colors.white54)),
            ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontFamily: 'Menlo')),
        ]),
      );
}
```

- [ ] **Step 2: Run analyze + tests**

Run: `flutter analyze && flutter test`
Expected: 0 issues, 26 tests pass.

- [ ] **Step 3: Commit**

```bash
git add lib/screens/host_result_screen.dart lib/widgets/player_card.dart
git commit -m "feat: localize host result screen + PlayerCard + clipboard export"
```

---

## Task 11: `web_i18n.dart` string table

**Files:**
- Create: `lib/services/web_i18n.dart`

- [ ] **Step 1: Create the file**

```dart
/// Locale-keyed string table used by the embedded HTTP server to localize
/// player-facing HTML/JS. Keep keys in sync with assets/web/player.js and
/// assets/web/result.html.
const Map<String, Map<String, String>> webStrings = {
  'en': {
    'loading': 'Loading…',
    'room': 'Room',
    'yourName': 'Your name',
    'displayName': 'Display name',
    'join': 'Join',
    'yourNumbers': 'Your numbers',
    'numberOfBuyIns': 'Number of buy-ins',
    'remainingChips': 'Remaining chips',
    'submit': 'Submit',
    'submitted': 'Submitted',
    'waitingForHost': 'Waiting for the host to settle.',
    'enterAName': 'enter a name',
    'settlement': 'Settlement',
    'configFmt': '{chips} chips per buy-in · {ratio} chips = 1{symbol}',
    'adjustmentFmt': 'Settled with a {chips}-chip recount adjustment',
    'receives': 'Receives',
    'pays': 'Pays',
    'even': 'Even.',
    'roomErrorRoomNotFound': 'Room not found',
    'roomErrorRoomClosed': 'Room is closed',
    'roomErrorRoomAlreadySettled': 'Room already settled',
    'roomErrorNameInvalid': 'Name must be 1–24 characters',
    'roomErrorNameTaken': 'Name taken',
    'roomErrorPlayerNotInRoom': 'Player not in room',
    'roomErrorBuyInCountInvalid': 'Buy-in count must be at least 1',
    'roomErrorRemainingChipsInvalid': "Remaining chips can't be negative",
    'roomErrorCodeGenerationFailed': 'Could not generate a room code, please try again',
    'roomErrorNotEnoughActivePlayers': 'Need at least 2 active players',
    'roomErrorConservationFailed': 'Off by {delta} chips',
  },
  'zh': {
    'loading': '加载中…',
    'room': '房间',
    'yourName': '你的名字',
    'displayName': '显示名称',
    'join': '加入',
    'yourNumbers': '你的数据',
    'numberOfBuyIns': '买入次数',
    'remainingChips': '剩余筹码',
    'submit': '提交',
    'submitted': '已提交',
    'waitingForHost': '等待主持人结算。',
    'enterAName': '请输入名字',
    'settlement': '结算',
    'configFmt': '每次买入 {chips} 筹码 · {ratio} 筹码 = 1{symbol}',
    'adjustmentFmt': '已按 {chips} 筹码差额调整结算',
    'receives': '收到',
    'pays': '支付',
    'even': '持平。',
    'roomErrorRoomNotFound': '找不到房间',
    'roomErrorRoomClosed': '房间已关闭',
    'roomErrorRoomAlreadySettled': '房间已结算',
    'roomErrorNameInvalid': '名字需为 1–24 个字符',
    'roomErrorNameTaken': '名字已被占用',
    'roomErrorPlayerNotInRoom': '玩家不在房间中',
    'roomErrorBuyInCountInvalid': '买入次数至少为 1',
    'roomErrorRemainingChipsInvalid': '剩余筹码不能为负',
    'roomErrorCodeGenerationFailed': '无法生成房间号,请重试',
    'roomErrorNotEnoughActivePlayers': '至少需要 2 名活跃玩家',
    'roomErrorConservationFailed': '相差 {delta} 筹码',
  },
};

/// Maps a [RoomErrorCode] enum-name (e.g. `'conservationFailed'`) to the
/// web_strings key for the localized message. The server uses this to map
/// caught exceptions back to player-facing text.
const Map<String, String> roomErrorWebKey = {
  'roomNotFound': 'roomErrorRoomNotFound',
  'roomClosed': 'roomErrorRoomClosed',
  'roomAlreadySettled': 'roomErrorRoomAlreadySettled',
  'nameInvalid': 'roomErrorNameInvalid',
  'nameTaken': 'roomErrorNameTaken',
  'playerNotInRoom': 'roomErrorPlayerNotInRoom',
  'buyInCountInvalid': 'roomErrorBuyInCountInvalid',
  'remainingChipsInvalid': 'roomErrorRemainingChipsInvalid',
  'codeGenerationFailed': 'roomErrorCodeGenerationFailed',
  'notEnoughActivePlayers': 'roomErrorNotEnoughActivePlayers',
  'conservationFailed': 'roomErrorConservationFailed',
};
```

- [ ] **Step 2: Run analyze + tests**

Run: `flutter analyze && flutter test`
Expected: 0 issues, 26 tests pass.

- [ ] **Step 3: Commit**

```bash
git add lib/services/web_i18n.dart
git commit -m "feat: web_i18n string table for player UI (en + zh)"
```

---

## Task 12: Embedded server — locale detection, T injection, localized errors

**Files:**
- Modify: `lib/services/embedded_server.dart`
- Modify: `test/http_handlers_test.dart`

- [ ] **Step 1: Replace `lib/services/embedded_server.dart`**

```dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import '../models/room.dart';
import 'room_repository.dart';
import 'web_i18n.dart';

class ColorUpServer {
  final RoomRepository repo;
  final Future<String> Function(String assetPath) _loadAsset;
  HttpServer? _httpServer;

  ColorUpServer(this.repo, {Future<String> Function(String)? loadAsset})
      : _loadAsset = loadAsset ?? rootBundle.loadString;

  int? get port => _httpServer?.port;

  Future<void> start({InternetAddress? address, int port = 0}) async {
    _httpServer = await io.serve(
      handler,
      address ?? InternetAddress.anyIPv4,
      port,
    );
  }

  Future<void> stop() async {
    await _httpServer?.close(force: true);
    _httpServer = null;
  }

  Handler get handler {
    final router = Router();

    router.get('/r/<code>', (Request req, String code) async {
      final html = await _loadAsset('assets/web/player.html');
      final locale = _pickLocale(req);
      return Response.ok(
        _inject(html, {
          'code': code,
          'translations': jsonEncode(webStrings[locale]),
        }),
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    router.get('/r/<code>/result', (Request req, String code) async {
      final html = await _loadAsset('assets/web/result.html');
      final room = repo.snapshot(code);
      if (room == null) return Response.notFound('room not found');
      final locale = _pickLocale(req);
      return Response.ok(
        _inject(html, {
          'code': code,
          'data': jsonEncode(_resultViewModel(room)),
          'translations': jsonEncode(webStrings[locale]),
        }),
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    router.get('/static/player.js', (Request _) async {
      return Response.ok(
        await _loadAsset('assets/web/player.js'),
        headers: {'content-type': 'application/javascript; charset=utf-8'},
      );
    });

    router.get('/static/player.css', (Request _) async {
      return Response.ok(
        await _loadAsset('assets/web/player.css'),
        headers: {'content-type': 'text/css; charset=utf-8'},
      );
    });

    router.get('/r/<code>/status', (Request _, String code) async {
      final room = repo.snapshot(code);
      if (room == null) return _json({'ok': false, 'error': 'room not found'}, 404);
      return _json({
        'ok': true,
        'status': room.status.name,
        'players': room.players
            .map((p) => {
                  'name': p.name,
                  'submitted': p.submission != null,
                  'absent': p.submission?.markedAbsent ?? false,
                })
            .toList(),
      });
    });

    router.post('/api/join', (Request req) => _handleJson(req, (body) async {
          await repo.joinRoom(code: body['code'] as String, name: body['name'] as String);
          return {'ok': true};
        }));

    router.post('/api/submit', (Request req) => _handleJson(req, (body) async {
          await repo.submitPlayer(
            code: body['code'] as String,
            name: body['name'] as String,
            buyInCount: body['buyInCount'] as int,
            remainingChips: body['remainingChips'] as int,
          );
          return {'ok': true};
        }));

    router.post('/api/mark-absent', (Request req) => _handleJson(req, (body) async {
          await repo.markAbsent(
            code: body['code'] as String,
            name: body['name'] as String,
          );
          return {'ok': true};
        }));

    router.post('/api/settle', (Request req) => _handleJson(req, (body) async {
          await repo.settleRoom(
            code: body['code'] as String,
            override: body['override'] == true,
          );
          return {'ok': true};
        }));

    return Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(_corsMiddleware)
        .addHandler(router.call);
  }

  String _pickLocale(Request req) {
    final header = req.headers['accept-language'] ?? '';
    final first = header.split(',').first.trim().toLowerCase();
    if (first.startsWith('zh')) return 'zh';
    return 'en';
  }

  String _localizeRoomError(String locale, RoomError e) {
    final key = roomErrorWebKey[e.code.name];
    if (key == null) return e.message;
    var template = webStrings[locale]?[key] ?? webStrings['en']![key] ?? e.message;
    if (e.extras != null) {
      e.extras!.forEach((k, v) {
        template = template.replaceAll('{$k}', '$v');
      });
    }
    return template;
  }

  Future<Response> _handleJson(
    Request req,
    Future<Map<String, dynamic>> Function(Map<String, dynamic>) fn,
  ) async {
    try {
      final body = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
      return _json(await fn(body));
    } on RoomError catch (e) {
      final locale = _pickLocale(req);
      return _json({
        'ok': false,
        'code': e.code.name,
        'error': _localizeRoomError(locale, e),
      }, 400);
    } catch (e) {
      return _json({'ok': false, 'error': 'bad request'}, 400);
    }
  }

  Response _json(Map<String, dynamic> body, [int status = 200]) {
    return Response(
      status,
      body: jsonEncode(body),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Middleware get _corsMiddleware => (handler) {
        return (req) async {
          if (req.method == 'OPTIONS') {
            return Response.ok('', headers: _corsHeaders);
          }
          final res = await handler(req);
          return res.change(headers: {...res.headers, ..._corsHeaders});
        };
      };

  static const _corsHeaders = {
    'access-control-allow-origin': '*',
    'access-control-allow-methods': 'GET, POST, OPTIONS',
    'access-control-allow-headers': 'content-type',
  };

  String _inject(String template, Map<String, String> vars) {
    var out = template;
    vars.forEach((k, v) => out = out.replaceAll('{{$k}}', v));
    return out;
  }

  Map<String, dynamic> _resultViewModel(Room room) {
    final transfers = room.settlement?.transfers ?? [];
    final active = room.players
        .where((p) => p.submission != null && !p.submission!.markedAbsent)
        .toList();
    final cards = active.map((p) {
      final chipsIn = p.submission!.buyInCount * room.config.startingAmount;
      final netMoney =
          ((p.submission!.remainingChips - chipsIn) / room.config.chipsPerUnit * 100).round() / 100;
      return {
        'name': p.name,
        'netMoney': netMoney,
        'paying': transfers
            .where((t) => t.from == p.name)
            .map((t) => {'to': t.to, 'amount': t.amount})
            .toList(),
        'receiving': transfers
            .where((t) => t.to == p.name)
            .map((t) => {'from': t.from, 'amount': t.amount})
            .toList(),
      };
    }).toList()
      ..sort((a, b) => (b['netMoney'] as num).compareTo(a['netMoney'] as num));

    return {
      'code': room.code,
      'symbol': room.config.currencySymbol.glyph,
      'startingAmount': room.config.startingAmount,
      'chipsPerUnit': room.config.chipsPerUnit,
      'adjustmentChips': room.settlement?.adjustmentChips,
      'cards': cards,
    };
  }
}
```

- [ ] **Step 2: Update `test/http_handlers_test.dart`**

Replace the entire file with:

```dart
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/shelf.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/embedded_server.dart';
import 'package:colorup/services/room_repository.dart';

Future<String> fakeAsset(String path) async {
  if (path.endsWith('player.html')) {
    return '<html data-code="{{code}}"><script>window.T={{translations}};</script></html>';
  }
  if (path.endsWith('result.html')) {
    return '<html data-payload=\'{{data}}\'><script>window.T={{translations}};</script></html>';
  }
  return '';
}

void main() {
  late RoomRepository repo;
  late ColorUpServer server;

  setUp(() {
    repo = RoomRepository();
    server = ColorUpServer(repo, loadAsset: fakeAsset);
  });

  Future<Response> hit(String method, String path,
      {Object? body, Map<String, String>? headers}) async {
    final req = Request(
      method,
      Uri.parse('http://localhost$path'),
      body: body == null ? null : jsonEncode(body),
      headers: {
        if (body != null) 'content-type': 'application/json',
        ...?headers,
      },
    );
    return server.handler(req);
  }

  test('join → submit → settle happy path via HTTP', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );

    var res = await hit('POST', '/api/join', body: {'code': code, 'name': 'Alice'});
    expect(res.statusCode, 200);
    res = await hit('POST', '/api/join', body: {'code': code, 'name': 'Bob'});
    expect(res.statusCode, 200);
    res = await hit('POST', '/api/submit',
        body: {'code': code, 'name': 'Alice', 'buyInCount': 1, 'remainingChips': 1500});
    expect(res.statusCode, 200);
    res = await hit('POST', '/api/submit',
        body: {'code': code, 'name': 'Bob', 'buyInCount': 1, 'remainingChips': 500});
    expect(res.statusCode, 200);
    res = await hit('POST', '/api/settle', body: {'code': code});
    expect(res.statusCode, 200);

    final room = repo.snapshot(code)!;
    expect(room.status, RoomStatus.settled);
  });

  test('rejects join on missing room with 400 and includes code', () async {
    final res = await hit('POST', '/api/join', body: {'code': '9999', 'name': 'X'});
    expect(res.statusCode, 400);
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['code'], 'roomNotFound');
    expect(body['error'], 'Room not found'); // default English
  });

  test('localizes RoomError per Accept-Language', () async {
    final res = await hit('POST', '/api/join',
        body: {'code': '9999', 'name': 'X'},
        headers: {'accept-language': 'zh-CN,zh;q=0.9,en;q=0.8'});
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['code'], 'roomNotFound');
    expect(body['error'], '找不到房间');
  });

  test('conservationFailed error substitutes delta in localized template', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'A');
    await repo.joinRoom(code: code, name: 'B');
    await repo.submitPlayer(code: code, name: 'A', buyInCount: 1, remainingChips: 1500);
    await repo.submitPlayer(code: code, name: 'B', buyInCount: 1, remainingChips: 400);

    final res = await hit('POST', '/api/settle',
        body: {'code': code}, headers: {'accept-language': 'zh'});
    expect(res.statusCode, 400);
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['code'], 'conservationFailed');
    expect(body['error'], '相差 100 筹码');
  });

  test('status endpoint returns roster', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'Alice');
    final res = await hit('GET', '/r/$code/status');
    expect(res.statusCode, 200);
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['status'], 'open');
    expect(body['players'], hasLength(1));
  });

  test('player.html injects translations script', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    final res = await hit('GET', '/r/$code', headers: {'accept-language': 'zh'});
    final body = await res.readAsString();
    expect(body, contains('"loading":"加载中…"'));
  });

  test('player.html falls back to English when Accept-Language missing', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    final res = await hit('GET', '/r/$code');
    final body = await res.readAsString();
    expect(body, contains('"loading":"Loading…"'));
  });
}
```

- [ ] **Step 3: Run tests**

Run: `flutter test test/http_handlers_test.dart`
Expected: 7 tests pass (was 3; added 4 — code field, zh localization, conservation delta substitution, T injection, English fallback).

Run: `flutter test`
Expected: 30 tests pass (26 + 4 new).

- [ ] **Step 4: Run analyze**

Run: `flutter analyze`
Expected: 0 issues.

- [ ] **Step 5: Commit**

```bash
git add lib/services/embedded_server.dart test/http_handlers_test.dart
git commit -m "feat: server-side i18n — locale detection, T injection, RoomError localization"
```

---

## Task 13: Player HTML/JS — read from `window.T`

**Files:**
- Modify: `assets/web/player.html`
- Modify: `assets/web/player.js`
- Modify: `assets/web/result.html`

- [ ] **Step 1: Replace `assets/web/player.html`**

```html
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>ColorUp room {{code}}</title>
<link rel="stylesheet" href="/static/player.css">
</head>
<body>
<div id="root" data-code="{{code}}"></div>
<script>window.T = {{translations}};</script>
<script src="/static/player.js"></script>
</body>
</html>
```

(Removed the literal "Loading…" text — player.js now renders the localized loading state.)

- [ ] **Step 2: Replace `assets/web/player.js`**

```js
(function () {
  const T = window.T || {};
  function t(key) { return T[key] || key; }
  function fmt(tmpl, vars) {
    return Object.entries(vars).reduce(
      (acc, [k, v]) => acc.split('{' + k + '}').join(String(v)),
      tmpl
    );
  }

  const root = document.getElementById('root');
  const code = root.dataset.code;
  const nameKey = `colorup:name:${code}`;
  const stored = sessionStorage.getItem(nameKey);

  function el(html) { const d = document.createElement('div'); d.innerHTML = html.trim(); return d.firstChild; }
  function clear() { root.innerHTML = ''; }
  function showError(msg) {
    const e = document.querySelector('.error');
    if (e) e.textContent = msg;
  }

  async function post(path, body) {
    const res = await fetch(path, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(body),
    });
    return res.json();
  }

  async function fetchStatus() {
    const res = await fetch(`/r/${code}/status`);
    return res.json();
  }

  function escapeHtml(s) {
    return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  }

  function renderLoading() {
    clear();
    root.appendChild(el(`<div class="muted">${escapeHtml(t('loading'))}</div>`));
  }

  function renderJoin() {
    clear();
    root.appendChild(el(`<div>
      <div class="label">${escapeHtml(t('room'))}</div>
      <div class="code">${escapeHtml(code)}</div>
      <h1 style="margin-top:1rem">${escapeHtml(t('yourName'))}</h1>
      <div class="field">
        <input id="name" maxlength="24" autofocus placeholder="${escapeHtml(t('displayName'))}">
      </div>
      <button class="primary" id="join">${escapeHtml(t('join'))}</button>
      <div class="error"></div>
    </div>`));
    document.getElementById('join').addEventListener('click', async () => {
      const name = document.getElementById('name').value.trim();
      if (!name) return showError(t('enterAName'));
      const r = await post('/api/join', { code, name });
      if (!r.ok) return showError(r.error);
      sessionStorage.setItem(nameKey, name);
      renderSubmit(name);
    });
  }

  function renderSubmit(name) {
    clear();
    root.appendChild(el(`<div>
      <div class="label">${escapeHtml(code + ' · ' + name)}</div>
      <h1 style="margin-top:0.4rem">${escapeHtml(t('yourNumbers'))}</h1>
      <div class="field">
        <div class="label">${escapeHtml(t('numberOfBuyIns'))}</div>
        <input type="number" id="buyIns" min="1" value="1">
      </div>
      <div class="field">
        <div class="label">${escapeHtml(t('remainingChips'))}</div>
        <input type="number" id="remaining" min="0" placeholder="0">
      </div>
      <button class="primary" id="submit">${escapeHtml(t('submit'))}</button>
      <div class="error"></div>
    </div>`));
    document.getElementById('submit').addEventListener('click', async () => {
      const buyInCount = Number(document.getElementById('buyIns').value);
      const remainingChips = Number(document.getElementById('remaining').value);
      const r = await post('/api/submit', { code, name, buyInCount, remainingChips });
      if (!r.ok) return showError(r.error);
      renderWaiting(name);
    });
  }

  function renderWaiting(name) {
    clear();
    root.appendChild(el(`<div>
      <div class="label">${escapeHtml(code + ' · ' + name)}</div>
      <h1>${escapeHtml(t('submitted'))}</h1>
      <p class="muted">${escapeHtml(t('waitingForHost'))}</p>
    </div>`));
    const poll = setInterval(async () => {
      const s = await fetchStatus();
      if (s.status === 'settled') {
        clearInterval(poll);
        window.location.href = `/r/${code}/result`;
      }
    }, 5000);
  }

  // Bootstrap
  renderLoading();
  if (stored) {
    fetchStatus().then(s => {
      if (s.status === 'settled') {
        window.location.href = `/r/${code}/result`;
        return;
      }
      const me = (s.players || []).find(p => p.name.toLowerCase() === stored.toLowerCase());
      if (me && me.submitted) renderWaiting(stored);
      else if (me) renderSubmit(stored);
      else renderJoin();
    });
  } else {
    renderJoin();
  }
})();
```

- [ ] **Step 3: Replace `assets/web/result.html`**

```html
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>ColorUp · room {{code}}</title>
<link rel="stylesheet" href="/static/player.css">
</head>
<body>
<div id="result-root" data-payload='{{data}}'></div>
<script>window.T = {{translations}};</script>
<script>
(function () {
  const T = window.T || {};
  function t(k) { return T[k] || k; }
  function fmt(tmpl, vars) {
    return Object.entries(vars).reduce(
      (acc, [k, v]) => acc.split('{' + k + '}').join(String(v)),
      tmpl
    );
  }
  function escapeHtml(s) {
    return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  }

  const data = JSON.parse(document.getElementById('result-root').dataset.payload);
  const root = document.getElementById('result-root');
  root.innerHTML = '';
  const header = document.createElement('div');
  const configLine = fmt(t('configFmt'), {
    chips: data.startingAmount,
    ratio: data.chipsPerUnit,
    symbol: data.symbol,
  });
  const adjustmentLine = data.adjustmentChips != null
    ? `<div class="note">${escapeHtml(fmt(t('adjustmentFmt'), {chips: data.adjustmentChips}))}</div>`
    : '';
  header.innerHTML = `<div class="label">${escapeHtml(t('room') + ' ' + data.code)}</div><h1>${escapeHtml(t('settlement'))}</h1>
    <div class="muted" style="font-size:0.85rem">${escapeHtml(configLine)}</div>
    ${adjustmentLine}`;
  root.appendChild(header);
  const fmtMoney = (n) => `${n > 0 ? '+' : n < 0 ? '-' : ''}${data.symbol}${Math.abs(n).toFixed(2)}`;
  for (const c of data.cards) {
    const card = document.createElement('div');
    card.className = 'card';
    let inner = `<div class="row"><div><strong>${escapeHtml(c.name)}</strong></div>
      <div class="mono ${c.netMoney > 0 ? 'pos' : c.netMoney < 0 ? 'neg' : 'muted'}">${escapeHtml(fmtMoney(c.netMoney))}</div></div>`;
    if (c.receiving.length) {
      inner += `<div class="section"><div class="label">${escapeHtml(t('receives'))}</div>` +
        c.receiving.map(tx => `<div class="row"><span>${escapeHtml(tx.from)}</span><span class="mono">${escapeHtml(data.symbol + tx.amount.toFixed(2))}</span></div>`).join('') +
        `</div>`;
    }
    if (c.paying.length) {
      inner += `<div class="section"><div class="label">${escapeHtml(t('pays'))}</div>` +
        c.paying.map(tx => `<div class="row"><span>${escapeHtml(tx.to)}</span><span class="mono">${escapeHtml(data.symbol + tx.amount.toFixed(2))}</span></div>`).join('') +
        `</div>`;
    }
    if (!c.receiving.length && !c.paying.length) inner += `<div class="muted section">${escapeHtml(t('even'))}</div>`;
    card.innerHTML = inner;
    root.appendChild(card);
  }
})();
</script>
</body>
</html>
```

- [ ] **Step 4: Run analyze + tests**

Run: `flutter analyze && flutter test`
Expected: 0 issues, 30 tests pass.

- [ ] **Step 5: Commit**

```bash
git add assets/web/player.html assets/web/player.js assets/web/result.html
git commit -m "feat: player UI reads localized strings from window.T"
```

---

## Task 14: Manual smoke test on a real device (user runs)

This task has no code — it verifies the new behavior on hardware.

- [ ] **Step 1: Run on iPhone**

Run: `flutter run -d "William's iPhone"`
Expected: app launches.

- [ ] **Step 2: Verify auto-detected locale**

If the iPhone is set to English: app appears in English. If set to 中文 (Simplified Chinese): app appears in Chinese throughout. Subtitle, button labels, AppBar all switch.

- [ ] **Step 3: Verify language picker**

Tap the language icon (top-right). Bottom sheet appears with three options. Pick 中文 → all strings switch to Chinese without restart. Pick English → switch back. Pick System → returns to OS default.

- [ ] **Step 4: Verify back button — empty room**

Create a room. Before any player joins, tap the back arrow → returns to landing screen with no prompt.

- [ ] **Step 5: Verify back button — populated room**

Create a room. Join from a second phone's browser (any submitted name). Tap back arrow → "Discard this room?" dialog (localized) appears. Tap Cancel → still on host screen. Tap back arrow again → Discard → returns to landing. Second phone's poll returns 404 silently.

- [ ] **Step 6: Verify player-side localization**

On a second phone, set browser/system language to Chinese. Scan QR. Player UI is in Chinese — "你的名字", "加入", "提交", etc.

On a third phone in English, scan the same QR. Player UI is in English.

- [ ] **Step 7: Verify server-side error localization**

On the Chinese-locale phone, try to join with an empty name or one >24 chars → error appears in Chinese ("名字需为 1–24 个字符" or "名字已被占用" if duplicate).

- [ ] **Step 8: Verify settlement override flow**

Create a room with 2 players. Submit chips with a small mismatch (e.g. A buyIns=1 remaining=1500, B buyIns=1 remaining=498 — off by 2). Tap Settle. Override dialog title shows "Off by 2 chips" (or "相差 2 筹码" in Chinese). Tap Override → settles. Result screen shows "Settled with a 2-chip recount adjustment" (or "已按 2 筹码差额调整结算").

- [ ] **Step 9: Verify "Copy as text"**

On the result screen tap "复制为文本" (or "Copy as text"). Paste into Notes — text is in the host's current language.

- [ ] **Step 10: No commit if everything passed**

If any step fails, report which one and what you saw.

---

## Final Verification Checklist

- [ ] `flutter analyze` — 0 errors, 0 warnings.
- [ ] `flutter test` — 30/30 tests pass.
- [ ] Manual smoke test (Task 14) passed on a real device with at least one second browser.
- [ ] `git log --oneline` — every task has at least one commit.

---

## Out of scope (Phase 2 and beyond)

- "Host ended the session" message in `player.js` when the room is removed mid-poll.
- Locales beyond en + zh.
- RTL layout.
- Pluralization with ICU rules (current keys are non-plural strings).
- A third-party translation pipeline.
