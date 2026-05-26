# Stage 2b — Host Building Blocks Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Build the tested, reusable pieces the Host screen (H2) needs — chip reconciliation, host-view helpers (buy-in price label, roster ordering, submission progress), a `StepperField` widget, and the shared `YourNumbersForm` (S3) — so Stage 2c can assemble the screen from solid parts.

**Architecture:** Pure functions in `lib/services/host_view.dart` (no Flutter deps) for reconciliation/price/sort/progress; two reusable widgets in `lib/widgets/`. The `YourNumbersForm` is the single shared entry form used by the host's own card (2c), the host's admin-edit-guest sheet (2c), and the player web form (later, P2) — so its API takes everything via parameters and reports via a callback; it owns no app state.

**Tech Stack:** Flutter 3.44 / Dart 3.12, Material 3, the Stage-1 design system (`AppField`, `AppCard`, `AppPalette`, `AppText`).

**Conventions:** single quotes, explicit return types, no `print`. Gate per task: `flutter analyze` → exactly "No issues found!" and `flutter test` → all green. Do NOT run `flutter run/build/install` (user drives Xcode).

**Grounding facts (verified):**
- `RoomConfig` (lib/models/room.dart): `int startingAmount`, `double chipsPerUnit`, `CurrencySymbol currencySymbol`. `CurrencySymbol` has `.glyph` (¥/$/€/£).
- `Player` (lib/models/player.dart): `String name`, `PlayerSubmission? submission`. `PlayerSubmission`: `int buyInCount`, `int remainingChips`, `DateTime submittedAt`, `bool markedAbsent`.
- `Room`: `String code`, `List<Player> players`, `RoomConfig config`.
- `formatSigned(double, CurrencySymbol)` / `formatMoney(double, CurrencySymbol)` exist in lib/format.dart.
- Net money for a player = `(remainingChips - buyInCount * startingAmount) / chipsPerUnit`.
- "Active submission" = `submission != null && !submission.markedAbsent`.

---

## File Structure

**Create:**
- `lib/services/host_view.dart` — pure helpers: `HostReconciliation` + `hostReconciliation()`, `buyInPriceLabel()`, `rosterForDisplay()`, `SubmissionProgress` + `submissionProgress()`
- `lib/widgets/stepper_field.dart` — `StepperField` (− value +)
- `lib/widgets/your_numbers_form.dart` — `YourNumbersForm` (S3)
- Tests under `test/services/` and `test/widgets/`

No existing files are modified in this stage (assembly happens in 2c).

---

### Task 1: Chip reconciliation helper

**Files:**
- Create: `lib/services/host_view.dart`
- Test: `test/services/host_reconciliation_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/services/host_view.dart';

Player _p(String name, {int? buyIns, int? chips, bool absent = false}) {
  final pl = Player(name: name, joinedAt: DateTime(2026));
  if (buyIns != null) {
    pl.submission = PlayerSubmission(
      buyInCount: buyIns,
      remainingChips: chips ?? 0,
      submittedAt: DateTime(2026),
      markedAbsent: absent,
    );
  }
  return pl;
}

Room _room(List<Player> players) => Room(
      code: '1234',
      createdAt: DateTime(2026),
      status: RoomStatus.open,
      config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: players,
    );

void main() {
  test('sums entered vs expected chips over active submissions only', () {
    final r = _room([
      _p('A', buyIns: 1, chips: 1500), // active
      _p('B', buyIns: 1, chips: 500), // active
      _p('C', buyIns: 1, chips: 0, absent: true), // excluded
      _p('D'), // not submitted, excluded
    ]);
    final rec = hostReconciliation(r);
    expect(rec.expectedChips, 2000); // (1+1) * 1000
    expect(rec.enteredChips, 2000); // 1500 + 500
    expect(rec.deltaChips, 0);
    expect(rec.balanced, isTrue);
  });

  test('reports a negative delta when chips are missing', () {
    final r = _room([
      _p('A', buyIns: 1, chips: 800),
      _p('B', buyIns: 1, chips: 0),
    ]);
    final rec = hostReconciliation(r);
    expect(rec.expectedChips, 2000);
    expect(rec.enteredChips, 800);
    expect(rec.deltaChips, -1200);
    expect(rec.balanced, isFalse);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/services/host_reconciliation_test.dart`
Expected: FAIL — URI `package:colorup/services/host_view.dart` doesn't exist.

- [ ] **Step 3: Create `lib/services/host_view.dart` with the reconciliation helper**

```dart
import '../models/player.dart';
import '../models/room.dart';

/// Running chip tally for the Host screen's pre-settle reconciliation line.
class HostReconciliation {
  final int enteredChips;
  final int expectedChips;
  const HostReconciliation({required this.enteredChips, required this.expectedChips});

  int get deltaChips => enteredChips - expectedChips;
  bool get balanced => deltaChips == 0;
}

bool _isActive(Player p) => p.submission != null && !p.submission!.markedAbsent;

/// Chips on the table vs. chips bought in, over players who have submitted and
/// are not marked absent. `balanced` means the room will settle without an
/// off-by-N override.
HostReconciliation hostReconciliation(Room room) {
  int entered = 0;
  int expected = 0;
  for (final p in room.players) {
    if (!_isActive(p)) continue;
    entered += p.submission!.remainingChips;
    expected += p.submission!.buyInCount * room.config.startingAmount;
  }
  return HostReconciliation(enteredChips: entered, expectedChips: expected);
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/services/host_reconciliation_test.dart`
Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/services/host_view.dart test/services/host_reconciliation_test.dart
git commit -m "feat(host): chip reconciliation helper"
```

---

### Task 2: Host-view helpers (price label, roster order, progress)

**Files:**
- Modify: `lib/services/host_view.dart`
- Test: `test/services/host_view_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/services/host_view.dart';

Player _p(String name, {bool submitted = false, bool absent = false}) {
  final pl = Player(name: name, joinedAt: DateTime(2026));
  if (submitted) {
    pl.submission = PlayerSubmission(
      buyInCount: 1,
      remainingChips: 1000,
      submittedAt: DateTime(2026),
      markedAbsent: absent,
    );
  }
  return pl;
}

Room _room(List<Player> players, {double rate = 50}) => Room(
      code: '1234',
      createdAt: DateTime(2026),
      status: RoomStatus.open,
      config: RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: rate,
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: players,
    );

void main() {
  test('buyInPriceLabel shows whole prices without decimals, else 2dp', () {
    expect(buyInPriceLabel(_room([]).config), r'$20');
    expect(buyInPriceLabel(_room([], rate: 1000 / 25).config), r'$25');
    expect(buyInPriceLabel(_room([], rate: 1000 / 22.5).config), r'$22.50');
  });

  test('rosterForDisplay excludes the host and floats waiting to the top', () {
    final r = _room([
      _p('Host', submitted: true),
      _p('Submitted', submitted: true),
      _p('Waiting'),
      _p('Absent', submitted: true, absent: true),
    ]);
    final names = rosterForDisplay(r, hostName: 'Host').map((p) => p.name).toList();
    expect(names, <String>['Waiting', 'Submitted', 'Absent']); // host removed, waiting first, absent last
  });

  test('submissionProgress counts active submissions among non-absent, non-host', () {
    final r = _room([
      _p('Host', submitted: true),
      _p('A', submitted: true),
      _p('B'),
      _p('C', submitted: true, absent: true),
    ]);
    final prog = submissionProgress(r, hostName: 'Host');
    expect(prog.entered, 1); // A only (B waiting, C absent, Host excluded)
    expect(prog.active, 2); // A + B (absent + host excluded)
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/services/host_view_test.dart`
Expected: FAIL — `buyInPriceLabel` / `rosterForDisplay` / `submissionProgress` undefined.

- [ ] **Step 3: Append to `lib/services/host_view.dart`** (add `import '../format.dart';` is NOT needed — we format inline; keep existing imports)

Add these to the file (after the existing code):

```dart
/// "$20" (whole) or "$22.50" (fractional) — the buy-in price implied by
/// startingAmount / chipsPerUnit, for the Host config pill.
String buyInPriceLabel(RoomConfig config) {
  final double price = config.startingAmount / config.chipsPerUnit;
  final bool whole = (price - price.roundToDouble()).abs() < 0.005;
  final String body = whole ? price.toStringAsFixed(0) : price.toStringAsFixed(2);
  return '${config.currencySymbol.glyph}$body';
}

/// Roster as shown on Host: the host is removed (they have their own card),
/// players still waiting float to the top, then submitted, then absent; ties
/// keep join order.
List<Player> rosterForDisplay(Room room, {required String? hostName}) {
  int rank(Player p) {
    if (p.submission == null) return 0; // waiting
    if (p.submission!.markedAbsent) return 2; // absent
    return 1; // submitted
  }

  final List<Player> list = room.players
      .where((p) => hostName == null || p.name != hostName)
      .toList();
  list.sort((a, b) {
    final int byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;
    return a.joinedAt.compareTo(b.joinedAt);
  });
  return list;
}

/// How many guests have entered, out of those still expected to (active =
/// submitted-or-waiting, excluding absent and the host).
class SubmissionProgress {
  final int entered;
  final int active;
  const SubmissionProgress({required this.entered, required this.active});
}

SubmissionProgress submissionProgress(Room room, {required String? hostName}) {
  int entered = 0;
  int active = 0;
  for (final p in room.players) {
    if (hostName != null && p.name == hostName) continue;
    if (p.submission != null && p.submission!.markedAbsent) continue;
    active += 1;
    if (p.submission != null) entered += 1;
  }
  return SubmissionProgress(entered: entered, active: active);
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/services/host_view_test.dart && flutter test`
Expected: new tests PASS; full suite green.

- [ ] **Step 5: Commit**

```bash
git add lib/services/host_view.dart test/services/host_view_test.dart
git commit -m "feat(host): buyInPriceLabel + rosterForDisplay + submissionProgress helpers"
```

---

### Task 3: `StepperField` widget

**Files:**
- Create: `lib/widgets/stepper_field.dart`
- Test: `test/widgets/stepper_field_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/stepper_field.dart';

void main() {
  testWidgets('+ and − change the value within bounds', (tester) async {
    int value = 1;
    await tester.pumpWidget(StatefulBuilder(builder: (context, setState) {
      return MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StepperField(
            value: value,
            min: 1,
            max: 3,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      );
    }));

    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('stepperPlus')));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);

    // clamps at min: tapping − twice from 2 stops at 1
    await tester.tap(find.byKey(const Key('stepperMinus')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('stepperMinus')));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/stepper_field_test.dart`
Expected: FAIL — URI for `stepper_field.dart` doesn't exist.

- [ ] **Step 3: Implement `lib/widgets/stepper_field.dart`**

```dart
import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

/// A bounded − / value / + stepper for small integer counts (e.g. buy-ins).
class StepperField extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const StepperField({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 20,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;

    Widget btn(String glyph, Key key, VoidCallback? onTap) {
      return InkWell(
        key: key,
        onTap: onTap,
        child: Container(
          width: 48,
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          color: palette.surfaceAlt,
          child: Text(
            glyph,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: onTap == null ? palette.muted : theme.colorScheme.primary,
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: <Widget>[
          btn('−', const Key('stepperMinus'),
              value > min ? () => onChanged(value - 1) : null),
          Expanded(
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'DMMono',
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          btn('+', const Key('stepperPlus'),
              value < max ? () => onChanged(value + 1) : null),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/stepper_field_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/stepper_field.dart test/widgets/stepper_field_test.dart
git commit -m "feat(widgets): StepperField bounded integer stepper"
```

---

### Task 4: `YourNumbersForm` widget (S3)

**Files:**
- Create: `lib/widgets/your_numbers_form.dart`
- Test: `test/widgets/your_numbers_form_test.dart`

**Design:** Self-contained form. Owns the live edit state (name/buyIns/chips), computes the net preview itself, shows the anti-troll soft warning, and calls `onSubmit(name, buyIns, chips)`. Name field is locked (read-only) when `nameLocked` is true. `errorText` is for an external error (e.g. name taken) shown under the button.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/your_numbers_form.dart';

const _config = RoomConfig(
  startingAmount: 1000,
  chipsPerUnit: 50,
  currencySymbol: CurrencySymbol.dollar,
);

Future<void> _pump(WidgetTester tester, void Function(String, int, int) onSubmit,
    {bool nameLocked = false, String? initialName}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: YourNumbersForm(
        initialName: initialName,
        nameLocked: nameLocked,
        initialBuyIns: 2,
        initialChips: 2800,
        config: _config,
        onSubmit: onSubmit,
      ),
    ),
  ));
}

void main() {
  testWidgets('shows the live net for the initial values', (tester) async {
    await _pump(tester, (_, __, ___) {});
    // (2800 - 2*1000)/50 = +$16.00
    expect(find.text(r'+$16.00'), findsOneWidget);
  });

  testWidgets('submits the entered name/buyIns/chips', (tester) async {
    String? gotName;
    int? gotBuyIns;
    int? gotChips;
    await _pump(tester, (n, b, c) {
      gotName = n;
      gotBuyIns = b;
      gotChips = c;
    });
    await tester.enterText(find.byKey(const Key('ynName')), 'William');
    await tester.tap(find.byKey(const Key('ynSubmit')));
    await tester.pump();
    expect(gotName, 'William');
    expect(gotBuyIns, 2);
    expect(gotChips, 2800);
  });

  testWidgets('locked name is read-only and prefilled', (tester) async {
    await _pump(tester, (_, __, ___) {}, nameLocked: true, initialName: 'Jake');
    expect(find.text('Jake'), findsOneWidget);
    final TextField field = tester.widget(find.byKey(const Key('ynName')));
    expect(field.enabled, isFalse);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/your_numbers_form_test.dart`
Expected: FAIL — URI for `your_numbers_form.dart` doesn't exist.

- [ ] **Step 3: Implement `lib/widgets/your_numbers_form.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../format.dart';
import '../models/room.dart';
import '../theme/app_palette.dart';
import '../widgets/primary_button.dart';
import '../widgets/stepper_field.dart';

/// The shared "Your numbers" entry form (S3). Used by the host's own card, the
/// host's admin-edit-guest sheet, and (later) the player web form. Owns its
/// edit state; reports via [onSubmit]. Pure UI — no providers.
class YourNumbersForm extends StatefulWidget {
  final String? initialName;
  final bool nameLocked;
  final int initialBuyIns;
  final int? initialChips;
  final RoomConfig config;
  final int? softMaxChips;
  final String submitLabel;
  final String? errorText;
  final void Function(String name, int buyIns, int chips) onSubmit;

  const YourNumbersForm({
    super.key,
    required this.config,
    required this.onSubmit,
    this.initialName,
    this.nameLocked = false,
    this.initialBuyIns = 1,
    this.initialChips,
    this.softMaxChips,
    this.submitLabel = 'Save',
    this.errorText,
  });

  @override
  State<YourNumbersForm> createState() => _YourNumbersFormState();
}

class _YourNumbersFormState extends State<YourNumbersForm> {
  late final TextEditingController _name;
  late final TextEditingController _chips;
  late int _buyIns;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initialName ?? '');
    _chips = TextEditingController(text: widget.initialChips?.toString() ?? '')
      ..addListener(_refresh);
    _buyIns = widget.initialBuyIns;
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _chips.dispose();
    super.dispose();
  }

  int? get _chipsValue => int.tryParse(_chips.text);

  double? get _net {
    final int? chips = _chipsValue;
    if (chips == null) return null;
    final int chipsIn = _buyIns * widget.config.startingAmount;
    return (chips - chipsIn) / widget.config.chipsPerUnit;
  }

  bool get _overMax =>
      widget.softMaxChips != null &&
      _chipsValue != null &&
      _chipsValue! > widget.softMaxChips!;

  void _submit() {
    final String name = _name.text.trim();
    final int? chips = _chipsValue;
    if (name.isEmpty || chips == null) return;
    widget.onSubmit(name, _buyIns, chips);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final double? net = _net;
    final bool isWin = (net ?? 0) >= 0;

    InputDecoration deco({String? suffix}) => InputDecoration(
          filled: true,
          fillColor: widget.nameLocked
              ? palette.surfaceAlt
              : theme.colorScheme.surface,
          suffixText: suffix,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: palette.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: theme.colorScheme.primary, width: 1.5),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: palette.border),
          ),
        );

    Widget label(String text) => Text(
          text.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10,
            letterSpacing: 1.0,
            fontWeight: FontWeight.w600,
            color: palette.muted,
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        label('Your name'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('ynName'),
          controller: _name,
          enabled: !widget.nameLocked,
          decoration: deco(),
        ),
        const SizedBox(height: 14),
        label('Buy-ins'),
        StepperField(
          value: _buyIns,
          min: 1,
          max: 20,
          onChanged: (v) => setState(() => _buyIns = v),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            label('Remaining chips'),
            InkWell(
              key: const Key('ynLostItAll'),
              onTap: () {
                _chips.text = '0';
                _refresh();
              },
              child: Text(
                'Lost it all (0)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('ynChips'),
          controller: _chips,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly
          ],
          style: const TextStyle(fontFamily: 'DMMono'),
          decoration: deco(suffix: 'chips'),
        ),
        if (_overMax)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'More chips than are in the game. Double-check.',
              style: TextStyle(fontSize: 11, color: palette.muted),
            ),
          ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Your net', style: TextStyle(color: palette.muted, fontSize: 12)),
              Text(
                net == null ? '—' : formatSigned(net, widget.config.currencySymbol),
                style: TextStyle(
                  fontFamily: 'DMMono',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: net == null
                      ? palette.muted
                      : (isWin ? palette.win : palette.loss),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          key: const Key('ynSubmit'),
          label: widget.submitLabel,
          onPressed: _submit,
        ),
        if (widget.errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              widget.errorText!,
              style: TextStyle(fontSize: 13, color: palette.loss),
            ),
          ),
      ],
    );
  }
}
```

- [ ] **Step 4: Run test + full suite + analyze**

Run: `flutter test test/widgets/your_numbers_form_test.dart && flutter test && flutter analyze`
Expected: 3 form tests PASS; full suite green; analyze exactly "No issues found!".

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/your_numbers_form.dart test/widgets/your_numbers_form_test.dart
git commit -m "feat(widgets): YourNumbersForm shared entry form (S3)"
```

---

## Stage-end verification

- [ ] Run `flutter analyze && flutter test` → "No issues found!" and all green.
- [ ] These are non-visible building blocks (no screen wired them in yet) — no Xcode rebuild needed; Stage 2c assembles them into the Host screen.

---

## Self-Review

**Spec coverage (H2 locked + S3 locked):**
- Chip reconciliation (improvement #1) → Task 1. ✓
- Submission progress + waiting-first sort (improvement #2) → Task 2. ✓
- Host excluded from roster (decision 1B) → `rosterForDisplay` excludes hostName, Task 2. ✓
- Short config pill price ("$20 buy-in", decision 2A) → `buyInPriceLabel`, Task 2. ✓
- Buy-ins stepper (S3 #1) → Task 3. ✓
- S3 form: name+lock, stepper, remaining chips, "lost it all" (#4), live net (#2), anti-troll soft guard (#5) → Task 4. ✓

**Deferred to Stage 2c (screen assembly) — intentionally NOT here:** QR/code hero + Copy/Share (#3), connection chip (#4), the ⋯ admin menu (Edit numbers + Mark absent, decisions 4B/5B), Settle CTA + helper + reconciliation line placement, auto-poll, leave/discard + override dialogs. **Deferred to Stage 4:** currency override button. **Deferred to Stage 8:** motion + haptics (StepperField/form are static here).

**Placeholder scan:** none — full code in every step.

**Type consistency:** `HostReconciliation`/`SubmissionProgress` fields match their tests; `rosterForDisplay`/`submissionProgress` take `required String? hostName`; `YourNumbersForm` ctor params (`initialName`/`nameLocked`/`initialBuyIns`/`initialChips`/`config`/`softMaxChips`/`submitLabel`/`errorText`/`onSubmit`) match its test and key names (`ynName`/`ynChips`/`ynSubmit`/`ynLostItAll`); `StepperField` keys (`stepperPlus`/`stepperMinus`) match its test; net math matches `formatSigned` and the verified net formula.
