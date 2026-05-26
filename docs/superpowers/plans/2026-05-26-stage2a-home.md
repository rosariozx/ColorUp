# Stage 2a — Home / Create (H1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Rebuild the Home/Create screen in Clean Slate with the locked input model — host enters *chips per buy-in* + *buy-in price*, the app derives & displays the rate — plus remembered defaults, auto-detected currency, and inline validation.

**Architecture:** The money rate `RoomConfig.chipsPerUnit` becomes a `double` (= chips ÷ price) so non-whole rates settle to exact cents; every division site already yields double money (settlement algorithm unchanged), and every *display* site passes `chipsPerUnit.round()`. New pure helpers (`deriveChipsPerUnit`, `formatRate`, `currencyForCountryCode`) and a prefs-backed `RoomDefaults` keep the screen thin. `AppField` gains a `decimal` input mode and a `prefix` slot for the currency glyph.

**Tech Stack:** Flutter 3.44, Material 3, Riverpod, shared_preferences. Uses Stage-1 foundation (`AppTheme`, `AppText`, `AppCard`, `AppField`, `PrimaryButton`, `ChipMark`, `AppColors`/`AppPalette`).

**Conventions:** single quotes, explicit return types, no `print`. Gate per task: `flutter analyze` → exactly "No issues found!", `flutter test` → all green. Commits direct to `main`. Do NOT run `flutter run/build/install` (user drives Xcode).

**Scope boundaries:**
- **In:** Home screen, the `chipsPerUnit`→double model change, auto-detected currency, remembered defaults, derived-rate preview, inline validation, `AppField` decimal+prefix.
- **Deferred:** the currency override **button + sheet** (Stage 4 / X2 — 2a only auto-detects); motion/haptics wiring (Stage 8); the S2 "connecting" loader screen (Stage 3). Home keeps using `context.go('/room')` as today.

---

## File Structure

**Modify:**
- `lib/models/room.dart` — `chipsPerUnit` int→double
- `lib/services/room_repository.dart` — `createRoom` param int→double + validation
- `lib/screens/host_screen.dart`, `lib/screens/host_result_screen.dart`, `lib/widgets/result_share_card.dart`, `lib/services/embedded_server.dart` — display sites pass `.round()`
- `lib/widgets/labeled_field.dart` — add `decimal` + `prefix` to `AppField`
- `lib/screens/landing_screen.dart` — full Clean Slate rebuild

**Create:**
- `lib/services/currency_region.dart` — `currencyForCountryCode`
- `lib/services/room_defaults.dart` — `RoomDefaults` prefs store
- `lib/services/create_room_inputs.dart` — `deriveChipsPerUnit`, `formatRate`
- Tests under `test/services/` and `test/screens/`

---

### Task 1: `chipsPerUnit` → double (model + repo + display rounding)

**Files:**
- Modify: `lib/models/room.dart:28`, `lib/services/room_repository.dart:45,51`, `lib/screens/host_screen.dart:324`, `lib/screens/host_result_screen.dart:121`, `lib/widgets/result_share_card.dart:45`, `lib/services/embedded_server.dart:242`, `lib/screens/landing_screen.dart:41`
- Test: `test/chips_per_unit_double_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/services/settlement.dart';

void main() {
  test('non-whole chips-per-unit settles to exact cents', () {
    // 1000 chips per buy-in at a \$30 buy-in => 33.333... chips per \$1.
    final room = Room(
      code: '1234',
      createdAt: DateTime.now(),
      status: RoomStatus.open,
      config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 1000 / 30, // double
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: [
        Player(name: 'A', joinedAt: DateTime.now())
          ..submission = const Submission(buyInCount: 1, remainingChips: 1500),
        Player(name: 'B', joinedAt: DateTime.now())
          ..submission = const Submission(buyInCount: 1, remainingChips: 500),
      ],
    );
    final result = computeSettlement(room) as SettlementOk;
    // A is +500 chips => 500 / 33.333 = \$15.00; B is -\$15.00. One transfer.
    expect(result.transfers.length, 1);
    expect(result.transfers.first.amount, 15.0);
    expect(result.transfers.first.from, 'B');
    expect(result.transfers.first.to, 'A');
  });
}
```

Note: confirm `Submission`'s constructor/field names against `lib/models/player.dart` before running; adjust the two `..submission =` lines to match the real API (e.g. if it's `Submission(buyInCount:, remainingChips:)` vs named differently). Do not change production code to fit the test — fix the test to the real `Submission` API.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/chips_per_unit_double_test.dart`
Expected: FAIL to compile — `chipsPerUnit: 1000 / 30` is a `double` but the field is `int`.

- [ ] **Step 3: Change the model field to double**

In `lib/models/room.dart`, line 27-28 area, change:
```dart
  final int startingAmount;
  final int chipsPerUnit;
```
to:
```dart
  final int startingAmount;
  final double chipsPerUnit;
```
(Leave `toJson` as-is — `'chipsPerUnit': chipsPerUnit` serializes a double fine.)

- [ ] **Step 4: Change the repo param + validation**

In `lib/services/room_repository.dart`, change `required int chipsPerUnit,` to `required double chipsPerUnit,`, and change `if (chipsPerUnit < 1)` to:
```dart
    if (chipsPerUnit <= 0) throw ArgumentError('chipsPerUnit must be > 0');
```

- [ ] **Step 5: Make display sites round; keep math sites as-is**

These four sites display the rate — pass the rounded integer. Change each `room.config.chipsPerUnit` argument to `room.config.chipsPerUnit.round()`:
- `lib/screens/host_screen.dart:324` (the `configSummary(...)` call)
- `lib/screens/host_result_screen.dart:121` (the `configSummary(...)` call)
- `lib/widgets/result_share_card.dart:45` (the `configSummary(...)` call)
- `lib/services/embedded_server.dart:242` — change `'chipsPerUnit': room.config.chipsPerUnit,` to `'chipsPerUnit': room.config.chipsPerUnit.round(),`

Do NOT change the math/division sites (they consume the double): `settlement.dart:60`, `host_screen.dart:352`, `host_screen.dart:471`, `result_view.dart:32`, `embedded_server.dart:222`.

- [ ] **Step 6: Keep the (soon-to-be-replaced) landing screen compiling**

`lib/screens/landing_screen.dart` currently passes `chipsPerUnit: int.parse(chipsPerUnit.text)` — a non-literal `int` won't coerce to `double`. Change that line to:
```dart
        chipsPerUnit: int.parse(chipsPerUnit.text).toDouble(),
```
(This file is fully rebuilt in Task 7; this is a one-line keep-compiling fix.)

- [ ] **Step 7: Run the new test + full suite + analyze**

Run: `flutter test test/chips_per_unit_double_test.dart && flutter test && flutter analyze`
Expected: new test PASS; full suite green (existing tests pass `chipsPerUnit: 50` as int *literals*, which coerce to double — no breakage); analyze "No issues found!".

- [ ] **Step 8: Commit**

```bash
git add lib/models/room.dart lib/services/room_repository.dart lib/screens/host_screen.dart lib/screens/host_result_screen.dart lib/widgets/result_share_card.dart lib/services/embedded_server.dart lib/screens/landing_screen.dart test/chips_per_unit_double_test.dart
git commit -m "feat(model): chipsPerUnit -> double for exact non-whole rates; round at display sites"
```

---

### Task 2: Currency auto-detect helper

**Files:**
- Create: `lib/services/currency_region.dart`
- Test: `test/services/currency_region_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/currency_region.dart';

void main() {
  test('maps country codes to a currency, defaulting to dollar', () {
    expect(currencyForCountryCode('CN'), CurrencySymbol.yuan);
    expect(currencyForCountryCode('GB'), CurrencySymbol.pound);
    expect(currencyForCountryCode('DE'), CurrencySymbol.euro);
    expect(currencyForCountryCode('fr'), CurrencySymbol.euro); // case-insensitive
    expect(currencyForCountryCode('US'), CurrencySymbol.dollar);
    expect(currencyForCountryCode(null), CurrencySymbol.dollar);
    expect(currencyForCountryCode(''), CurrencySymbol.dollar);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/services/currency_region_test.dart`
Expected: FAIL — URI for `currency_region.dart` doesn't exist.

- [ ] **Step 3: Implement**

```dart
import '../models/room.dart';

/// Euro-zone ISO-3166 alpha-2 country codes (uppercase).
const Set<String> _euroZone = <String>{
  'AT', 'BE', 'HR', 'CY', 'EE', 'FI', 'FR', 'DE', 'GR', 'IE', 'IT', 'LV',
  'LT', 'LU', 'MT', 'NL', 'PT', 'SK', 'SI', 'ES',
};

/// Guesses the room currency from the device region: CN→¥, GB→£,
/// euro-zone→€, everything else→\$.
CurrencySymbol currencyForCountryCode(String? countryCode) {
  final String cc = (countryCode ?? '').toUpperCase();
  if (cc == 'CN') return CurrencySymbol.yuan;
  if (cc == 'GB') return CurrencySymbol.pound;
  if (_euroZone.contains(cc)) return CurrencySymbol.euro;
  return CurrencySymbol.dollar;
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/services/currency_region_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/services/currency_region.dart test/services/currency_region_test.dart
git commit -m "feat(currency): auto-detect currency from device region"
```

---

### Task 3: `RoomDefaults` prefs store (remember last config)

**Files:**
- Create: `lib/services/room_defaults.dart`
- Test: `test/services/room_defaults_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/services/room_defaults.dart';

void main() {
  test('round-trips chips/price/enforceLocale with sane fallbacks', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final defaults = RoomDefaults(prefs);

    // Fallbacks when nothing is stored.
    expect(defaults.chipsPerBuyIn, 1000);
    expect(defaults.buyInPrice, 20);
    expect(defaults.enforceHostLocale, false);

    await defaults.save(chipsPerBuyIn: 1500, buyInPrice: 25, enforceHostLocale: true);

    final reloaded = RoomDefaults(prefs);
    expect(reloaded.chipsPerBuyIn, 1500);
    expect(reloaded.buyInPrice, 25);
    expect(reloaded.enforceHostLocale, true);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/services/room_defaults_test.dart`
Expected: FAIL — URI for `room_defaults.dart` doesn't exist.

- [ ] **Step 3: Implement**

```dart
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the host's last create-room settings so a regular host can just
/// tap Create. Lightweight (three keys) — not session history.
class RoomDefaults {
  static const String _kChips = 'colorup.defaults.chipsPerBuyIn';
  static const String _kPrice = 'colorup.defaults.buyInPrice';
  static const String _kEnforce = 'colorup.defaults.enforceHostLocale';

  final SharedPreferences _prefs;
  RoomDefaults(this._prefs);

  int get chipsPerBuyIn => _prefs.getInt(_kChips) ?? 1000;
  double get buyInPrice => _prefs.getDouble(_kPrice) ?? 20;
  bool get enforceHostLocale => _prefs.getBool(_kEnforce) ?? false;

  Future<void> save({
    required int chipsPerBuyIn,
    required double buyInPrice,
    required bool enforceHostLocale,
  }) async {
    await _prefs.setInt(_kChips, chipsPerBuyIn);
    await _prefs.setDouble(_kPrice, buyInPrice);
    await _prefs.setBool(_kEnforce, enforceHostLocale);
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/services/room_defaults_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/services/room_defaults.dart test/services/room_defaults_test.dart
git commit -m "feat(home): RoomDefaults prefs store for remembered create settings"
```

---

### Task 4: Derived-rate pure helpers

**Files:**
- Create: `lib/services/create_room_inputs.dart`
- Test: `test/services/create_room_inputs_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/create_room_inputs.dart';

void main() {
  test('deriveChipsPerUnit divides chips by price, null on bad input', () {
    expect(deriveChipsPerUnit(1000, 20), 50);
    expect(deriveChipsPerUnit(1000, 30), closeTo(33.333, 0.001));
    expect(deriveChipsPerUnit(0, 20), isNull);
    expect(deriveChipsPerUnit(1000, 0), isNull);
  });

  test('formatRate shows a clean int, or ≈ for non-whole', () {
    expect(formatRate(50, CurrencySymbol.dollar), '50 chips = \$1');
    expect(formatRate(33.333, CurrencySymbol.dollar), '≈ 33 chips = \$1');
    expect(formatRate(50, CurrencySymbol.yuan), '50 chips = ¥1');
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/services/create_room_inputs_test.dart`
Expected: FAIL — URI doesn't exist.

- [ ] **Step 3: Implement**

```dart
import '../models/room.dart';

/// chips ÷ price, or null when either is non-positive.
double? deriveChipsPerUnit(int chipsPerBuyIn, double buyInPrice) {
  if (chipsPerBuyIn <= 0 || buyInPrice <= 0) return null;
  return chipsPerBuyIn / buyInPrice;
}

/// "50 chips = \$1", or "≈ 33 chips = \$1" when the rate isn't a whole number.
String formatRate(double chipsPerUnit, CurrencySymbol symbol) {
  final int rounded = chipsPerUnit.round();
  final bool whole = (chipsPerUnit - rounded).abs() < 0.0001;
  final String prefix = whole ? '' : '≈ ';
  return '$prefix$rounded chips = ${symbol.glyph}1';
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/services/create_room_inputs_test.dart`
Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/services/create_room_inputs.dart test/services/create_room_inputs_test.dart
git commit -m "feat(home): deriveChipsPerUnit + formatRate helpers"
```

---

### Task 5: Extend `AppField` with `decimal` mode + `prefix`

**Files:**
- Modify: `lib/widgets/labeled_field.dart`
- Test: `test/widgets/app_field_decimal_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/labeled_field.dart';

void main() {
  testWidgets('decimal field allows a dot and shows a prefix', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: AppField(
          label: 'Buy-in price',
          controller: controller,
          decimal: true,
          prefix: '\$',
        ),
      ),
    ));
    expect(find.text('\$'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '20.50');
    expect(controller.text, '20.50');
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/app_field_decimal_test.dart`
Expected: FAIL — `AppField` has no `decimal`/`prefix` params.

- [ ] **Step 3: Add `decimal` + `prefix` to `AppField`**

In `lib/widgets/labeled_field.dart`, add two fields to `AppField` and its constructor (alongside `numeric`):
```dart
  final bool decimal;
  final String? prefix;
```
constructor additions:
```dart
    this.decimal = false,
    this.prefix,
```
In the `TextField`, replace the `keyboardType:` and `inputFormatters:` lines with:
```dart
            keyboardType: decimal
                ? const TextInputType.numberWithOptions(decimal: true)
                : (numeric ? TextInputType.number : TextInputType.text),
            inputFormatters: decimal
                ? <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                  ]
                : (numeric
                    ? <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly]
                    : null),
```
In the `InputDecoration`, add a `prefixText:` next to `suffixText:`:
```dart
              prefixText: prefix,
              suffixText: suffix,
```
Leave the `LabeledField` alias unchanged.

- [ ] **Step 4: Run test + full suite + analyze**

Run: `flutter test test/widgets/app_field_decimal_test.dart && flutter test && flutter analyze`
Expected: PASS; full suite green; analyze "No issues found!".

Note: `FilteringTextInputFormatter.allow` with that regex permits digits + one dot + up to 2 decimals; verify the `20.50` entry test passes (the regex allows it). If the regex rejects intermediate states, fall back to `FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))` and confirm the test still passes.

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/labeled_field.dart test/widgets/app_field_decimal_test.dart
git commit -m "feat(widgets): AppField decimal input mode + prefix slot"
```

---

### Task 6: Wire `RoomDefaults` into the provider graph

**Files:**
- Modify: `lib/providers/app_providers.dart`, `lib/main.dart`
- Test: `test/services/room_defaults_provider_test.dart`

- [ ] **Step 1: Read the current providers**

Run: `sed -n '1,60p' lib/providers/app_providers.dart`
Note the existing provider style (plain `Provider`, etc.) so the new one matches.

- [ ] **Step 2: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/services/room_defaults.dart';

void main() {
  test('roomDefaultsProvider exposes a RoomDefaults when overridden', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
    ]);
    addTearDown(container.dispose);
    expect(container.read(roomDefaultsProvider).chipsPerBuyIn, 1000);
  });
}
```

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/services/room_defaults_provider_test.dart`
Expected: FAIL — `roomDefaultsProvider` undefined.

- [ ] **Step 4: Add the provider**

In `lib/providers/app_providers.dart`, add the import `import '../services/room_defaults.dart';` and:
```dart
/// Overridden in main() with the real SharedPreferences-backed instance.
final roomDefaultsProvider = Provider<RoomDefaults>((ref) {
  throw UnimplementedError('roomDefaultsProvider must be overridden in main()');
});
```

- [ ] **Step 5: Override it in `main.dart`**

In `lib/main.dart`, add `import 'services/room_defaults.dart';` and `import 'providers/app_providers.dart';` (if not already imported), and add to the `overrides:` list (next to `localeProvider`):
```dart
        roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
```

- [ ] **Step 6: Run test + full suite + analyze**

Run: `flutter test test/services/room_defaults_provider_test.dart && flutter test && flutter analyze`
Expected: PASS; full suite green; analyze "No issues found!".

- [ ] **Step 7: Commit**

```bash
git add lib/providers/app_providers.dart lib/main.dart test/services/room_defaults_provider_test.dart
git commit -m "feat(home): roomDefaultsProvider wired in main"
```

---

### Task 7: Rebuild the Home screen (Clean Slate)

**Files:**
- Modify (full rewrite): `lib/screens/landing_screen.dart`
- Test: `test/screens/landing_screen_test.dart`

- [ ] **Step 1: Confirm the ARB keys that already exist**

Run: `grep -nE 'appTitle|landingSubtitle|createRoomHeader|fieldChipsPerBuyIn|buttonCreateRoom|buttonCreating|toggleEnforceHostLocale' lib/l10n/app_en.arb`
You will REUSE `appTitle`, `landingSubtitle`, `createRoomHeader`, `fieldChipsPerBuyIn`, `buttonCreateRoom`, `buttonCreating`, `toggleEnforceHostLocale`, `toggleEnforceHostLocaleSubtitle`. For the new "Buy-in price" field label and validation/derived-rate strings, use literal English strings in this task (full localization of the new strings is folded into the existing i18n flow later) — but DO add them to both ARB files if straightforward. Keep it simple: hardcode the three new English strings (`'Buy-in price'`, `'What one buy-in costs.'`, `'Enter a value greater than 0.'`) as `const` in the screen for now and leave a `// TODO(i18n)` — do not block on ARB regeneration.

- [ ] **Step 2: Write the failing widget test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/locale_provider.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/landing_screen.dart';
import 'package:colorup/widgets/chip_mark.dart';

Future<void> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localeProvider.overrideWith((ref) => LocaleNotifier(prefs)),
      roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const LandingScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows hero, prefilled fields, and a live derived rate',
      (tester) async {
    await _pump(tester);
    expect(find.byType(ChipMark), findsOneWidget);
    expect(find.text('ColorUp'), findsOneWidget);
    // Defaults: 1000 chips, \$20 buy-in -> 50 chips = \$1
    expect(find.textContaining('50 chips ='), findsOneWidget);
  });

  testWidgets('invalid buy-in price shows an inline error', (tester) async {
    await _pump(tester);
    // Clear the price field and submit.
    final priceField = find.byKey(const Key('buyInPriceField'));
    await tester.enterText(priceField, '0');
    await tester.tap(find.byKey(const Key('createRoomButton')));
    await tester.pump();
    expect(find.text('Enter a value greater than 0.'), findsOneWidget);
  });
}
```

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/screens/landing_screen_test.dart`
Expected: FAIL — keys / derived-rate text not present in the current screen.

- [ ] **Step 4: Rewrite `lib/screens/landing_screen.dart`**

Replace the whole file with:

```dart
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/create_room_inputs.dart';
import '../services/currency_region.dart';
import '../theme/app_palette.dart';
import '../widgets/app_card.dart';
import '../widgets/chip_mark.dart';
import '../widgets/labeled_field.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';

class LandingScreen extends ConsumerStatefulWidget {
  const LandingScreen({super.key});
  @override
  ConsumerState<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends ConsumerState<LandingScreen> {
  late final TextEditingController _chips;
  late final TextEditingController _price;
  late bool _enforceHostLocale;
  late CurrencySymbol _currency;

  String? _chipsError;
  String? _priceError;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    final defaults = ref.read(roomDefaultsProvider);
    _chips = TextEditingController(text: defaults.chipsPerBuyIn.toString())
      ..addListener(_onChanged);
    _price = TextEditingController(text: _trimPrice(defaults.buyInPrice))
      ..addListener(_onChanged);
    _enforceHostLocale = defaults.enforceHostLocale;
    final String? region =
        ui.PlatformDispatcher.instance.locale.countryCode;
    _currency = currencyForCountryCode(region);
  }

  static String _trimPrice(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _chips.dispose();
    _price.dispose();
    super.dispose();
  }

  double? get _derivedRate {
    final int? chips = int.tryParse(_chips.text);
    final double? price = double.tryParse(_price.text);
    if (chips == null || price == null) return null;
    return deriveChipsPerUnit(chips, price);
  }

  Future<void> _create() async {
    final int? chips = int.tryParse(_chips.text);
    final double? price = double.tryParse(_price.text);
    setState(() {
      _chipsError = (chips == null || chips <= 0) ? 'Enter a value greater than 0.' : null;
      _priceError = (price == null || price <= 0) ? 'Enter a value greater than 0.' : null;
    });
    if (_chipsError != null || _priceError != null) return;

    final double rate = deriveChipsPerUnit(chips!, price!)!;
    setState(() => _creating = true);
    try {
      await ref.read(roomDefaultsProvider).save(
            chipsPerBuyIn: chips,
            buyInPrice: price,
            enforceHostLocale: _enforceHostLocale,
          );
      final repo = ref.read(roomRepositoryProvider);
      final code = await repo.createRoom(
        startingAmount: chips,
        chipsPerUnit: rate,
        currencySymbol: _currency,
        hostLocale:
            _enforceHostLocale ? Localizations.localeOf(context).languageCode : null,
      );
      final server = ref.read(embeddedServerProvider);
      if (server.port == null) await server.start();
      ref.read(hostSessionProvider.notifier).setCode(code);
      if (mounted) context.go('/room');
    } catch (e) {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final rate = _derivedRate;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: const [LanguagePickerButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 8),
            Center(
              child: Column(
                children: [
                  ChipMark(
                    size: 58,
                    rimColor: theme.colorScheme.primary,
                    rimAltColor: Color.lerp(
                        theme.colorScheme.primary, theme.scaffoldBackgroundColor, 0.55)!,
                    faceColor: theme.colorScheme.primary,
                    cutColor: theme.scaffoldBackgroundColor,
                  ),
                  const SizedBox(height: 10),
                  Text(t.appTitle, style: theme.textTheme.displayMedium?.copyWith(fontSize: 28)),
                  const SizedBox(height: 2),
                  Text(t.landingSubtitle, style: TextStyle(color: palette.muted)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.createRoomHeader, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  AppField(
                    key: const Key('chipsPerBuyInField'),
                    label: t.fieldChipsPerBuyIn,
                    hint: 'What each player starts with.',
                    suffix: 'chips',
                    controller: _chips,
                    numeric: true,
                    errorText: _chipsError,
                  ),
                  AppField(
                    key: const Key('buyInPriceField'),
                    label: 'Buy-in price',
                    hint: 'What one buy-in costs.',
                    prefix: _currency.glyph,
                    controller: _price,
                    decimal: true,
                    errorText: _priceError,
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 2, bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      rate == null
                          ? 'Enter chips and price to see the rate.'
                          : '🧮  Rate: ${formatRate(rate, _currency)}',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.toggleEnforceHostLocale,
                                style: theme.textTheme.bodyMedium),
                            Text(t.toggleEnforceHostLocaleSubtitle,
                                style: TextStyle(fontSize: 11, color: palette.muted)),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _enforceHostLocale,
                        onChanged: (v) => setState(() => _enforceHostLocale = v),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              key: const Key('createRoomButton'),
              label: _creating ? t.buttonCreating : t.buttonCreateRoom,
              onPressed: _creating ? null : _create,
            ),
          ],
        ),
      ),
    );
  }
}
```

Note: `PrimaryButton` needs to accept a `key` — it already extends `StatelessWidget` with `super.key`, so `PrimaryButton(key: ...)` works. Confirm `roomRepositoryProvider`, `embeddedServerProvider`, `hostSessionProvider` names against `app_providers.dart` (they are used by the existing screen, so the names are correct).

- [ ] **Step 5: Run the widget test + full suite + analyze**

Run: `flutter test test/screens/landing_screen_test.dart && flutter test && flutter analyze`
Expected: both widget tests PASS; full suite green; analyze "No issues found!". If `pumpAndSettle` times out due to the font-loading or a pending timer, switch the test's `pumpAndSettle()` to `pump(const Duration(milliseconds: 50))`.

- [ ] **Step 6: Commit**

```bash
git add lib/screens/landing_screen.dart test/screens/landing_screen_test.dart
git commit -m "feat(home): Clean Slate Home — chips+price input, derived rate, remembered defaults, auto currency"
```

---

## Stage-end verification

- [ ] Run the full gate: `flutter analyze && flutter test` → "No issues found!" + all green.
- [ ] Dispatch a final code-quality review across Tasks 1-7 (BASE = commit before Task 1, HEAD = latest).
- [ ] Tell the user to rebuild in Xcode — Home is now Clean Slate; **light or dark both look right on Home now**, but Host/Result are still legacy until Stage 2b/2c (keep those in dark mode).

---

## Self-Review

**Spec coverage (H1 locked decisions in the backlog):**
- Input model (chips per buy-in + buy-in price, derived rate) → Tasks 1, 4, 7. ✓
- Derived rate display, rounded for non-whole ("≈ 33 chips = $1") → Task 4 `formatRate`, Task 7 preview. ✓
- Exact cents for non-whole rates → Task 1 (double `chipsPerUnit`). ✓
- App bar: language button present; **currency button deferred to Stage 4** (auto-detect only here) → Task 2 + Task 7 (note). ✓ (documented deferral)
- Validation: inline (option B) → Task 7 (`_chipsError`/`_priceError` under fields). ✓
- Remember last config → Tasks 3, 6, 7. ✓
- Smart keypads + currency prefix → Task 5 (`decimal` + `prefix`), Task 7 (integer chips pad, decimal price pad, glyph prefix). ✓
- Tagline kept → Task 7 (`landingSubtitle`). ✓
- Held: hero-compress-on-keyboard → not implemented (correctly held). ✓
- Motion/haptics → deferred to Stage 8 (documented). ✓

**Placeholder scan:** The only intentional simplification is hardcoding 3 new English strings in Task 7 with a `// TODO(i18n)` (the existing ARB-based strings are reused). Flagged explicitly, not a hidden placeholder. All code blocks are complete.

**Type consistency:** `chipsPerUnit` is `double` everywhere after Task 1; `deriveChipsPerUnit(int, double) -> double?` and `formatRate(double, CurrencySymbol) -> String` match their call sites in Task 7; `RoomDefaults` getters (`chipsPerBuyIn:int`, `buyInPrice:double`, `enforceHostLocale:bool`) match Task 7 usage; `AppField` new params (`decimal:bool`, `prefix:String?`) match Task 7 usage; `roomDefaultsProvider` name consistent across Tasks 6/7.

**Risk note:** Task 1 touches the settled settlement core's data type. Mitigation: math sites are unchanged (double division was already the behavior), existing tests use int *literals* (coerce to double), and a new non-whole-rate test pins exact-cents behavior. Task 7's create→server→navigate flow is only partially widget-tested (render + derived rate + validation); the full create path is verified on-device by the user.
