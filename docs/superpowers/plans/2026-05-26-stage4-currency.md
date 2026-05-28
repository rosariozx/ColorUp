# Stage 4 — Currency mid-session (X2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development.

**Goal:** Add the **currency override** the locked X2 spec calls for: a small app-bar button on Home / Host / Result that opens a sheet (Auto · ¥ $ € £), persists the choice across rooms, and — mid-session on Host/Result — updates the *active room's* `currencySymbol` so every amount re-renders and the player web picks it up on the next status poll. **Glyph-only**: swaps the symbol, no FX conversion.

**Architecture:**
- `CurrencyPreference` prefs store (analog of `RoomDefaults`) holds an *optional* `CurrencySymbol?` override (null = "Auto").
- `currencyPreferenceProvider` (a `Notifier`) exposes the current override + a setter; overridden in `main()` like the existing `roomDefaultsProvider`. `effectiveCurrencyProvider` resolves `override ?? currencyForCountryCode(deviceCC)`.
- `RoomConfig` gains a `copyWith({CurrencySymbol?})`; `Room.config` becomes mutable so the repo can swap it under the mutex. `RoomRepository.updateRoomCurrency(code, symbol)` rewrites the config and notifies status pollers.
- `CurrencyPickerButton` widget mirrors `LanguagePickerButton`: small bordered box showing the current glyph, taps → modal sheet (Auto + 4 options).
- Landing reads `effectiveCurrencyProvider` for new rooms (replaces the device-only auto-detect). Host & Result render the button in their app bar; tapping it updates *both* the global preference and the active room's currency.

**Tech Stack:** Flutter 3.44, Riverpod 2.6, `shared_preferences`.

**Conventions:** single quotes, explicit return types, no `print`. Gate per task: `flutter analyze` → exactly "No issues found!" and `flutter test` → all green. New strings hardcoded with `// TODO(i18n)` (no new ARB keys yet — they batch with the bigger i18n pass).

**Deferred:** Motion/haptics on the sheet (Stage 8); the language picker stays as-is.

---

## File Structure

**Create:**
- `lib/services/currency_preference.dart` — `CurrencyPreference` prefs store
- `lib/providers/currency_provider.dart` — `currencyPreferenceProvider` + `effectiveCurrencyProvider`
- `lib/widgets/currency_picker_button.dart` — the app-bar button + sheet
- Tests under `test/services/`, `test/widgets/`

**Modify:**
- `lib/models/room.dart` — `RoomConfig.copyWith`, `Room.config` no longer `final`
- `lib/services/room_repository.dart` — `updateRoomCurrency` method
- `lib/main.dart` — override `currencyPreferenceProvider`
- `lib/screens/landing_screen.dart` — read effective currency from provider; render `CurrencyPickerButton` next to `LanguagePickerButton`; on pick, update preference (new rooms only — no active room yet)
- `lib/screens/host_screen.dart`, `lib/screens/host_result_screen.dart` — render `CurrencyPickerButton`; on pick, update **both** preference and active room's currency via `updateRoomCurrency`

---

### Task 1: `CurrencyPreference` prefs store

**Files:** Create `lib/services/currency_preference.dart`; Test `test/services/currency_preference_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/currency_preference.dart';

void main() {
  test('round-trips an override; null clears it (Auto)', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final p = CurrencyPreference(prefs);
    expect(p.override, isNull);
    await p.set(CurrencySymbol.yuan);
    expect(CurrencyPreference(prefs).override, CurrencySymbol.yuan);
    await p.set(null);
    expect(CurrencyPreference(prefs).override, isNull);
  });

  test('survives unknown stored values gracefully', () async {
    SharedPreferences.setMockInitialValues({'colorup.pref.currency': 'gibberish'});
    final prefs = await SharedPreferences.getInstance();
    expect(CurrencyPreference(prefs).override, isNull);
  });
}
```

- [ ] **Step 2: Run, expect FAIL.**

- [ ] **Step 3: Implement `lib/services/currency_preference.dart`**

```dart
import 'package:shared_preferences/shared_preferences.dart';
import '../models/room.dart';

/// Persists the host's currency choice. Null means "Auto" (use the
/// device-region default). Stored as the [CurrencySymbol.name].
class CurrencyPreference {
  static const String _key = 'colorup.pref.currency';

  final SharedPreferences _prefs;
  CurrencyPreference(this._prefs);

  CurrencySymbol? get override {
    final String? raw = _prefs.getString(_key);
    if (raw == null) return null;
    for (final CurrencySymbol s in CurrencySymbol.values) {
      if (s.name == raw) return s;
    }
    return null;
  }

  Future<void> set(CurrencySymbol? value) async {
    if (value == null) {
      await _prefs.remove(_key);
    } else {
      await _prefs.setString(_key, value.name);
    }
  }
}
```

- [ ] **Step 4: Run, expect PASS + analyze clean.**
- [ ] **Step 5: Commit:** `git add lib/services/currency_preference.dart test/services/currency_preference_test.dart && git commit -m "feat(currency): persistent override (Auto / ¥ / \$ / € / £)"`

---

### Task 2: Currency providers + main wiring

**Files:** Create `lib/providers/currency_provider.dart`; Modify `lib/main.dart`; Test `test/providers/currency_provider_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/services/currency_preference.dart';

void main() {
  test('effective falls back to dollar when no override and no country', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      currencyPreferenceProvider.overrideWith(
          () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
      deviceCountryProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    expect(container.read(effectiveCurrencyProvider), CurrencySymbol.dollar);
  });

  test('override wins over device country', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      currencyPreferenceProvider.overrideWith(
          () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
      deviceCountryProvider.overrideWithValue('CN'),
    ]);
    addTearDown(container.dispose);
    expect(container.read(effectiveCurrencyProvider), CurrencySymbol.yuan);
    await container
        .read(currencyPreferenceProvider.notifier)
        .set(CurrencySymbol.pound);
    expect(container.read(effectiveCurrencyProvider), CurrencySymbol.pound);
  });
}
```

- [ ] **Step 2: Run, expect FAIL.**

- [ ] **Step 3: Implement `lib/providers/currency_provider.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/room.dart';
import '../services/currency_preference.dart';
import '../services/currency_region.dart';

/// The device's ISO country code. Overridden in main() from
/// `ui.PlatformDispatcher.instance.locale.countryCode`.
final deviceCountryProvider = Provider<String?>((ref) {
  throw UnimplementedError('deviceCountryProvider must be overridden in main()');
});

class CurrencyPreferenceNotifier extends Notifier<CurrencySymbol?> {
  final CurrencyPreference _store;
  CurrencyPreferenceNotifier(this._store);
  @override
  CurrencySymbol? build() => _store.override;

  Future<void> set(CurrencySymbol? value) async {
    await _store.set(value);
    state = value;
  }
}

/// Exposes the persisted override (null = Auto). Overridden in main().
final currencyPreferenceProvider =
    NotifierProvider<CurrencyPreferenceNotifier, CurrencySymbol?>(() {
  throw UnimplementedError('currencyPreferenceProvider must be overridden in main()');
});

/// The currency the app should use right now: explicit override, or
/// auto-detected from the device region.
final effectiveCurrencyProvider = Provider<CurrencySymbol>((ref) {
  final CurrencySymbol? override = ref.watch(currencyPreferenceProvider);
  if (override != null) return override;
  return currencyForCountryCode(ref.watch(deviceCountryProvider));
});
```

- [ ] **Step 4: Override in `lib/main.dart`**

Add imports:
```dart
import 'dart:ui' as ui;
import 'providers/currency_provider.dart';
import 'services/currency_preference.dart';
```
In `main()`, add to the `overrides:` list (next to the existing `roomDefaultsProvider`):
```dart
        deviceCountryProvider.overrideWithValue(
          ui.PlatformDispatcher.instance.locale.countryCode,
        ),
        currencyPreferenceProvider.overrideWith(
          () => CurrencyPreferenceNotifier(CurrencyPreference(prefs)),
        ),
```

- [ ] **Step 5: Run test + full suite + analyze.**
- [ ] **Step 6: Commit:** `git add lib/providers/currency_provider.dart lib/main.dart test/providers/currency_provider_test.dart && git commit -m "feat(currency): providers + main overrides (preference, device country, effective)"`

---

### Task 3: `RoomConfig.copyWith` + mutable `Room.config` + `updateRoomCurrency` repo method

**Files:** Modify `lib/models/room.dart`, `lib/services/room_repository.dart`; Test `test/services/room_repository_currency_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/room_repository.dart';

void main() {
  test('updateRoomCurrency swaps the symbol on the active room', () async {
    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    expect(repo.snapshot(code)!.config.currencySymbol, CurrencySymbol.dollar);

    await repo.updateRoomCurrency(code: code, symbol: CurrencySymbol.yuan);
    expect(repo.snapshot(code)!.config.currencySymbol, CurrencySymbol.yuan);
    // chipsPerUnit etc. unchanged
    expect(repo.snapshot(code)!.config.chipsPerUnit, 50);
    expect(repo.snapshot(code)!.config.startingAmount, 1000);
  });
}
```

- [ ] **Step 2: Run, expect FAIL.**

- [ ] **Step 3: `lib/models/room.dart` — add `copyWith` + un-final `Room.config`**

In the `RoomConfig` class, ADD this method (after the existing constructor/toJson):

```dart
  RoomConfig copyWith({
    int? startingAmount,
    double? chipsPerUnit,
    CurrencySymbol? currencySymbol,
    String? hostLocale,
  }) {
    return RoomConfig(
      startingAmount: startingAmount ?? this.startingAmount,
      chipsPerUnit: chipsPerUnit ?? this.chipsPerUnit,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      hostLocale: hostLocale ?? this.hostLocale,
    );
  }
```
(Confirm the existing `RoomConfig` constructor parameter names; adjust this method to match exactly. If `hostLocale` isn't a field, drop that line.)

In the `Room` class, CHANGE `final RoomConfig config;` to `RoomConfig config;` (drop `final`). Leave every other field as it was.

- [ ] **Step 4: `lib/services/room_repository.dart` — add `updateRoomCurrency`**

Below the existing `removeRoom` (or anywhere alongside the mutating methods), add:

```dart
  Future<void> updateRoomCurrency({
    required String code,
    required CurrencySymbol symbol,
  }) async {
    await _mutex.protect(() async {
      final Room? room = _rooms[code];
      if (room == null) {
        throw const RoomError(
            code: RoomErrorCode.roomNotFound, message: 'Room not found');
      }
      room.config = room.config.copyWith(currencySymbol: symbol);
    });
  }
```
NOTE: the `_mutex` name/import must match the existing pattern in the file (check how the other mutators wrap their bodies). Use the SAME pattern verbatim. `RoomError`'s ctor likely takes positional `code`/`message` — use the same form as `removeRoom`'s "room not found" raise. If `RoomError`'s constructor differs, mirror the existing usage in this file.

- [ ] **Step 5: Run test + full suite + analyze.**

Existing tests that build `Room` directly (e.g. settlement_test.dart) won't break — they pass `config:` to the `Room` ctor, which still works whether or not the field is `final`. JSON serialization is unchanged.

- [ ] **Step 6: Commit:** `git add lib/models/room.dart lib/services/room_repository.dart test/services/room_repository_currency_test.dart && git commit -m "feat(currency): RoomConfig.copyWith + mutable Room.config + repo updateRoomCurrency"`

---

### Task 4: `CurrencyPickerButton` widget

**Files:** Create `lib/widgets/currency_picker_button.dart`; Test `test/widgets/currency_picker_button_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/currency_picker_button.dart';

void main() {
  testWidgets('shows current glyph; sheet picks an override',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    CurrencySymbol? picked;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currencyPreferenceProvider.overrideWith(
            () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
        deviceCountryProvider.overrideWithValue('US'),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CurrencyPickerButton(onPicked: (v) => picked = v),
        ),
      ),
    ));
    expect(find.text(r'$'), findsOneWidget); // current glyph
    await tester.tap(find.byKey(const Key('currencyButton')));
    await tester.pumpAndSettle();
    expect(find.text('Auto'), findsOneWidget);
    await tester.tap(find.text('Yuan'));
    await tester.pumpAndSettle();
    expect(picked, CurrencySymbol.yuan);
  });
}
```

- [ ] **Step 2: Run, expect FAIL.**

- [ ] **Step 3: Implement `lib/widgets/currency_picker_button.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/room.dart';
import '../providers/currency_provider.dart';
import '../theme/app_palette.dart';

/// Small app-bar button showing the active currency glyph. Tapping opens a
/// sheet (Auto + ¥ / \$ / € / £) and calls [onPicked] with the chosen value
/// (null = Auto). Callers also persist via `currencyPreferenceProvider` and,
/// on Host/Result, push the change into the active room.
class CurrencyPickerButton extends ConsumerWidget {
  final void Function(CurrencySymbol? override) onPicked;
  const CurrencyPickerButton({super.key, required this.onPicked});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CurrencySymbol effective = ref.watch(effectiveCurrencyProvider);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        key: const Key('currencyButton'),
        onTap: () => _openSheet(context),
        borderRadius: BorderRadius.circular(9),
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: palette.border),
          ),
          child: Text(
            effective.glyph,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSheet(BuildContext context) async {
    final CurrencySymbol? choice = await showModalBottomSheet<_Choice>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text('Currency', // TODO(i18n)
                  style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
            ),
            ListTile(
              title: const Text('Auto'), // TODO(i18n)
              subtitle: const Text('From your device region.'), // TODO(i18n)
              onTap: () => Navigator.of(ctx).pop(const _Choice(null)),
            ),
            for (final entry in const <MapEntry<CurrencySymbol, String>>[
              MapEntry(CurrencySymbol.yuan, 'Yuan'),
              MapEntry(CurrencySymbol.dollar, 'Dollar'),
              MapEntry(CurrencySymbol.euro, 'Euro'),
              MapEntry(CurrencySymbol.pound, 'Pound'),
            ])
              ListTile(
                leading: SizedBox(
                  width: 22,
                  child: Center(
                    child: Text(entry.key.glyph,
                        style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontWeight: FontWeight.w700,
                            fontSize: 16)),
                  ),
                ),
                title: Text(entry.value), // TODO(i18n)
                onTap: () => Navigator.of(ctx).pop(_Choice(entry.key)),
              ),
          ],
        ),
      ),
    ).then((c) => c?.value);
    if (choice != null || _wasNullPick) {
      // ignore: use_build_context_synchronously
      onPicked(choice);
    }
    _wasNullPick = false;
  }

  // (we use a typed wrapper so a 'null' pick is distinguishable from "sheet
  // dismissed without a tap")
  static bool _wasNullPick = false;
}

class _Choice {
  final CurrencySymbol? value;
  const _Choice(this.value);
}
```
NOTE: the `_wasNullPick` static-flag trick is fragile — replace with a simpler pattern. Use a wrapper class `_Choice` (already shown). The `.then((c) => c?.value)` returns null when the sheet was dismissed without a tap (no `pop(_Choice)` happened), and the actual chosen value otherwise. So the implementer can SIMPLIFY by removing the `_wasNullPick` flag and instead:
- Capture the raw `_Choice?` (not unwrapped): `final _Choice? result = await showModalBottomSheet<_Choice>(...);`
- If `result == null` → user dismissed → do nothing.
- Else → `onPicked(result.value)` (which may be null = Auto).

Implementer: please use the cleaner `_Choice?`-based version (drop `_wasNullPick`). The intent is: dismissal does NOTHING; an explicit Auto tap calls `onPicked(null)`; explicit symbol tap calls `onPicked(symbol)`.

- [ ] **Step 4: Run test + analyze.**
- [ ] **Step 5: Commit:** `git add lib/widgets/currency_picker_button.dart test/widgets/currency_picker_button_test.dart && git commit -m "feat(currency): CurrencyPickerButton + sheet"`

---

### Task 5: Wire button into Landing, Host, Result

**Files:** Modify `lib/screens/landing_screen.dart`, `lib/screens/host_screen.dart`, `lib/screens/host_result_screen.dart`. No new test required (existing screen tests must keep passing).

**Behavior:**
- **Landing:** use `ref.watch(effectiveCurrencyProvider)` instead of computing `_currency` in `initState`. App-bar `actions` becomes `[CurrencyPickerButton(onPicked: _onCurrencyPicked), LanguagePickerButton()]` — currency LEFT of language. `_onCurrencyPicked` only persists (no active room).
- **Host:** add `CurrencyPickerButton` to the app-bar `actions` left of `LanguagePickerButton`. On pick: persist AND call `repo.updateRoomCurrency` for the active room, then bump `hostSessionProvider` so the screen rebuilds with new glyphs.
- **Result:** same as Host (button + persist + updateRoomCurrency). The room is settled but `currencySymbol` is purely display; updating it is safe.

**Patterns to use** (captured-before-await + mounted-guard):

```dart
// In LandingScreen state class:
Future<void> _onCurrencyPicked(CurrencySymbol? choice) async {
  await ref.read(currencyPreferenceProvider.notifier).set(choice);
}
```

```dart
// In HostScreen state class (already has `code` access via hostSessionProvider):
Future<void> _onCurrencyPicked(CurrencySymbol? choice) async {
  await ref.read(currencyPreferenceProvider.notifier).set(choice);
  final String? code = ref.read(hostSessionProvider).code;
  if (code == null) return;
  final CurrencySymbol effective = ref.read(effectiveCurrencyProvider);
  await ref.read(roomRepositoryProvider)
      .updateRoomCurrency(code: code, symbol: effective);
  if (!mounted) return;
  ref.read(hostSessionProvider.notifier).bump();
}
```

```dart
// HostResultScreen is a ConsumerWidget — make the handler take `ref`:
Future<void> _onCurrencyPicked(WidgetRef ref, CurrencySymbol? choice) async {
  await ref.read(currencyPreferenceProvider.notifier).set(choice);
  final String? code = ref.read(hostSessionProvider).code;
  if (code == null) return;
  final CurrencySymbol effective = ref.read(effectiveCurrencyProvider);
  await ref.read(roomRepositoryProvider)
      .updateRoomCurrency(code: code, symbol: effective);
  ref.read(hostSessionProvider.notifier).bump();
}
```
And pass `(c) => _onCurrencyPicked(ref, c)` to the button.

**Landing's existing `_currency` field** can be deleted; replace usages with `final CurrencySymbol effective = ref.watch(effectiveCurrencyProvider);` inside `build()`, and use `effective.glyph` in the buy-in price field's `prefix`, and pass `currencySymbol: effective` to `repo.createRoom`. **Don't initialize `_currency` in initState anymore.**

- [ ] **Step 1: Update Landing** as described.
- [ ] **Step 2: Update Host** — add button; add handler.
- [ ] **Step 3: Update Result** — add button; add handler.
- [ ] **Step 4: Run full suite + analyze.** Existing landing/host/result tests pass providers (`roomDefaultsProvider` etc.); they will need to also override `currencyPreferenceProvider` + `deviceCountryProvider`, or the screens will throw `UnimplementedError`. Add these two overrides to each test's `ProviderScope` (use mock prefs + null country, mirroring the Task-2 test).
- [ ] **Step 5: Commit:** `git add lib/screens/landing_screen.dart lib/screens/host_screen.dart lib/screens/host_result_screen.dart test/screens/landing_screen_test.dart test/screens/host_screen_test.dart test/screens/host_result_screen_test.dart test/app_theme_wiring_test.dart && git commit -m "feat(currency): wire CurrencyPickerButton into Landing/Host/Result (mid-session updates active room)"`

---

## Stage-end verification

- [ ] `flutter analyze && flutter test` → green.
- [ ] Tell user: currency now overridable from any of Home/Host/Result; the active room's amounts re-render on change; player web picks it up on its next status poll. To smoke-test: create a room in `$`, open Host, tap the `$` button → pick Yuan → every `$` becomes `¥`.

## Self-Review

**Spec coverage (X2):** auto-detect ✓ (kept from Stage 2a), small app-bar button showing current glyph ✓ (Task 4), 4 options + Auto ✓ (sheet in Task 4), persists ✓ (Task 1+2), changeable mid-session ✓ (Tasks 3+5), no FX conversion ✓ (we only swap the symbol field — no math touched).
**Deferred (noted):** sheet motion/haptics → Stage 8; the language picker UI restyle isn't this stage.
**Placeholder scan:** none — full code. The Task-4 simplification note ("drop `_wasNullPick`, use `_Choice?`") explicitly tells the implementer to use the cleaner pattern.
**Type consistency:** `CurrencySymbol`/`.glyph` reused; `currencyPreferenceProvider` ↔ `CurrencyPreferenceNotifier` types match; `updateRoomCurrency` named-args match the test; widget `onPicked: void Function(CurrencySymbol?)` matches all three screen handlers.
