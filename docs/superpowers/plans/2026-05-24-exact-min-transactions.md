# Exact Minimum-Transaction Settlement Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the greedy settlement with a provably minimum-transaction solver: partition balances into the maximum number of zero-sum groups, then settle each group greedily — yielding `n − k` transfers (the true minimum).

**Architecture:** `computeSettlement` keeps its net computation, conservation check, and rounding-residual absorption. Only the final transfer-generation step changes: compute integer-cent nets → find the maximum zero-sum partition by backtracking → settle each group with the existing greedy (extracted as `_greedyTransfers`). Deterministic output. Exact always (no cap); O(n) memory backtracking.

**Tech Stack:** Dart 3.12 / Flutter 3.44, `flutter_test`. Pure algorithm — no new dependencies, no UI, no platform code.

**Working Directory:** `/Users/williamchen/Documents/GitHub/ColorUp/`. Branch `main`. Current suite: 39 tests, `flutter analyze` 0/0.

**Spec:** `docs/superpowers/specs/2026-05-24-exact-min-transactions-design.md`.

**Note for the executor:** per `CLAUDE.md`, do NOT run `flutter build`/`flutter install`/`flutter run` (the user drives Xcode builds). `flutter analyze` and `flutter test` are expected and required. Commit directly to `main`.

---

## File Structure (delta)

```
lib/services/settlement.dart        # MODIFY: extract _greedyTransfers; add _maxZeroSumPartition; rewire computeSettlement
test/settlement_test.dart           # UNCHANGED expected to stay green (greedy was already optimal on these fixtures)
test/settlement_optimality_test.dart # NEW: room-8067 fixture + random property/optimality harness
```

**Responsibility:** `settlement.dart` stays the single home of the pure algorithm. `_greedyTransfers` settles one group; `_maxZeroSumPartition` finds the grouping; `computeSettlement` orchestrates. The new test file is an independent verifier (its own brute-force + greedy references, not reusing prod internals).

---

## Task 1: Extract the greedy into `_greedyTransfers` (behavior-preserving refactor)

**Files:**
- Modify: `lib/services/settlement.dart`

This isolates the existing greedy loop into a function that settles a list of nets, called once on the full set. Output is byte-identical to today; the existing `settlement_test.dart` is the safety net (no new test).

- [ ] **Step 1: Add the `_greedyTransfers` function**

In `lib/services/settlement.dart`, add this function just above the `class _Net` declaration (near the bottom):

```dart
/// Settles one group of nets using the greedy largest-creditor ↔ largest-debtor
/// match. Returns the transfers; for an atomic zero-sum group of size m this is
/// exactly m-1 transfers. Deterministic (amount desc, then name asc).
List<Transfer> _greedyTransfers(List<_Net> groupNets) {
  final losers = groupNets
      .where((n) => n.netMoney < 0)
      .map((n) => _Balance(n.name, _round2(-n.netMoney)))
      .toList()
    ..sort((a, b) => b.amount.compareTo(a.amount) != 0
        ? b.amount.compareTo(a.amount)
        : a.name.compareTo(b.name));

  final winners = groupNets
      .where((n) => n.netMoney > 0)
      .map((n) => _Balance(n.name, n.netMoney))
      .toList()
    ..sort((a, b) => b.amount.compareTo(a.amount) != 0
        ? b.amount.compareTo(a.amount)
        : a.name.compareTo(b.name));

  final transfers = <Transfer>[];
  while (losers.isNotEmpty && winners.isNotEmpty) {
    final l = losers.first;
    final w = winners.first;
    final pay = _round2(l.amount < w.amount ? l.amount : w.amount);
    transfers.add(Transfer(from: l.name, to: w.name, amount: pay));
    losers[0] = _Balance(l.name, _round2(l.amount - pay));
    winners[0] = _Balance(w.name, _round2(w.amount - pay));
    if (losers.first.amount == 0) losers.removeAt(0);
    if (winners.isNotEmpty && winners.first.amount == 0) winners.removeAt(0);
  }
  return transfers;
}
```

- [ ] **Step 2: Replace the inline greedy block in `computeSettlement`**

Find this block (the current lines from `final losers = nets` through `return SettlementOk(transfers, adjustmentChips);`):

```dart
  final losers = nets
      .where((n) => n.netMoney < 0)
      .map((n) => _Balance(n.name, _round2(-n.netMoney)))
      .toList()
    ..sort((a, b) => b.amount.compareTo(a.amount) != 0
        ? b.amount.compareTo(a.amount)
        : a.name.compareTo(b.name));

  final winners = nets
      .where((n) => n.netMoney > 0)
      .map((n) => _Balance(n.name, n.netMoney))
      .toList()
    ..sort((a, b) => b.amount.compareTo(a.amount) != 0
        ? b.amount.compareTo(a.amount)
        : a.name.compareTo(b.name));

  final transfers = <Transfer>[];
  while (losers.isNotEmpty && winners.isNotEmpty) {
    final l = losers.first;
    final w = winners.first;
    final pay = _round2(l.amount < w.amount ? l.amount : w.amount);
    transfers.add(Transfer(from: l.name, to: w.name, amount: pay));
    losers[0] = _Balance(l.name, _round2(l.amount - pay));
    winners[0] = _Balance(w.name, _round2(w.amount - pay));
    if (losers.first.amount == 0) losers.removeAt(0);
    if (winners.isNotEmpty && winners.first.amount == 0) winners.removeAt(0);
  }

  return SettlementOk(transfers, adjustmentChips);
```

Replace it with:

```dart
  final transfers = _greedyTransfers(nets);
  return SettlementOk(transfers, adjustmentChips);
```

(`_greedyTransfers` ignores zero nets internally, so passing the full `nets` list is equivalent to the old winners/losers filtering.)

- [ ] **Step 3: Run analyze + the full suite**

Run: `flutter analyze`
Expected: 0 issues.

Run: `flutter test`
Expected: 39 tests pass, unchanged. (Pure refactor — every existing `settlement_test.dart` assertion must still hold.)

- [ ] **Step 4: Commit**

```bash
git add lib/services/settlement.dart
git commit -m "refactor: extract _greedyTransfers from computeSettlement"
```

---

## Task 2: Exact maximum zero-sum partition (TDD)

**Files:**
- Create: `test/settlement_optimality_test.dart`
- Modify: `lib/services/settlement.dart`

The room-8067 game is the failing test: greedy settles it in 9, the minimum is 7. We write that expectation first, watch it fail, then implement the partition.

- [ ] **Step 1: Write the failing test file**

Create `test/settlement_optimality_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/settlement.dart';

/// Builds a settle-able Room whose active players have the given net dollars.
/// chipsPerUnit=1, startingAmount=base, buyIns=1 → net money = remaining - base.
Room makeRoomFromNets(Map<String, int> nets) {
  const base = 1000000; // large enough that remaining stays >= 0
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  return Room(
    code: '0000',
    createdAt: epoch,
    status: RoomStatus.open,
    config: const RoomConfig(
      startingAmount: base,
      chipsPerUnit: 1,
      currencySymbol: CurrencySymbol.dollar,
    ),
    players: [
      for (final entry in nets.entries)
        Player(
          name: entry.key,
          joinedAt: epoch,
          submission: PlayerSubmission(
            buyInCount: 1,
            remainingChips: base + entry.value,
            submittedAt: epoch,
          ),
        ),
    ],
  );
}

/// Applies transfers and asserts every player's resulting net matches [nets]
/// (compared in integer cents to avoid float drift).
void expectConserves(List<Transfer> transfers, Map<String, int> nets) {
  final tally = {for (final name in nets.keys) name: 0.0};
  for (final t in transfers) {
    tally[t.from] = (tally[t.from] ?? 0) - t.amount;
    tally[t.to] = (tally[t.to] ?? 0) + t.amount;
  }
  for (final entry in nets.entries) {
    expect((tally[entry.key]! * 100).round(), entry.value * 100,
        reason: '${entry.key} net mismatch');
  }
}

void main() {
  test('settles room 8067 in the minimum 7 transfers (greedy gave 9)', () {
    const nets = {
      'Xiaoxiao': 15,
      'William': 13,
      'Jimmy': 7,
      'Zhuoxi': 5,
      'Tony': 4,
      'Jiaming': 3,
      'Jake': -20,
      'Amy': -18,
      'Weihang': -7,
      'Arrow': -2,
    };
    final result = computeSettlement(makeRoomFromNets(nets)) as SettlementOk;
    expect(result.transfers.length, 7);
    expectConserves(result.transfers, nets);
  });
}
```

- [ ] **Step 2: Run it — the count assertion fails**

Run: `flutter test test/settlement_optimality_test.dart`
Expected: FAIL — `expect(result.transfers.length, 7)` reports 9 (the greedy result). Conservation passes.

- [ ] **Step 3: Add `_maxZeroSumPartition` to `lib/services/settlement.dart`**

Add this function just above the `class _Net` declaration (next to `_greedyTransfers`):

```dart
/// Partitions [nonZero] nets into the maximum number of disjoint subgroups
/// whose balances each sum to zero. Works in integer cents so the zero-sum
/// test is exact. Deterministic for a fixed input order: player 0 (the lowest
/// in canonical order) is placed first and subsets are enumerated by ascending
/// bitmask. Exponential worst case, instant for realistic table sizes.
List<List<_Net>> _maxZeroSumPartition(List<_Net> nonZero) {
  if (nonZero.isEmpty) return const [];
  final n = nonZero.length;
  final cents = [for (final net in nonZero) (net.netMoney * 100).round()];
  final full = (1 << n) - 1;

  List<_Net>? bestGroup;
  List<List<_Net>>? bestRest;
  var bestLen = 0;

  // Player 0 must belong to exactly one zero-sum group. Enumerate every subset
  // that contains it and sums to zero, recurse on the remainder, keep the most
  // groups (first found wins ties → deterministic).
  for (var mask = 1; mask <= full; mask++) {
    if ((mask & 1) == 0) continue; // must contain player 0
    var sum = 0;
    var bits = 0;
    for (var i = 0; i < n; i++) {
      if ((mask >> i) & 1 == 1) {
        sum += cents[i];
        bits++;
      }
    }
    if (sum != 0) continue;
    // Upper bound: this group plus at most (n - bits) singletons can't beat
    // the best already found — prune.
    if (1 + (n - bits) <= bestLen) continue;

    final group = <_Net>[];
    final rest = <_Net>[];
    for (var i = 0; i < n; i++) {
      ((mask >> i) & 1 == 1 ? group : rest).add(nonZero[i]);
    }
    final restPartition = _maxZeroSumPartition(rest);
    if (1 + restPartition.length > bestLen) {
      bestLen = 1 + restPartition.length;
      bestGroup = group;
      bestRest = restPartition;
    }
  }

  // The full set always sums to zero, so a partition is always found.
  return [bestGroup!, ...bestRest!];
}
```

- [ ] **Step 4: Rewire `computeSettlement` to partition then settle per group**

Find the block added in Task 1:

```dart
  final transfers = _greedyTransfers(nets);
  return SettlementOk(transfers, adjustmentChips);
```

Replace it with:

```dart
  final nonZero = nets.where((n) => n.netMoney != 0).toList()
    ..sort((a, b) => a.name.compareTo(b.name));
  final groups = _maxZeroSumPartition(nonZero);
  final transfers = <Transfer>[
    for (final group in groups) ..._greedyTransfers(group),
  ];
  return SettlementOk(transfers, adjustmentChips);
```

- [ ] **Step 5: Run the optimality test**

Run: `flutter test test/settlement_optimality_test.dart`
Expected: PASS — room 8067 now settles in 7 transfers and conserves.

- [ ] **Step 6: Run the full suite + analyze**

Run: `flutter test`
Expected: 40 tests pass. The existing `settlement_test.dart` assertions are unchanged — on those tiny fixtures greedy was already optimal and the partition produces the same transfer lists (e.g. the "deterministic tie order" case still yields `[B→A 10, D→C 10]`). If any existing expected transfer list differs, STOP and report: it must still conserve and have a count ≤ the old one; update the expectation only if both hold.

Run: `flutter analyze`
Expected: 0 issues.

- [ ] **Step 7: Commit**

```bash
git add lib/services/settlement.dart test/settlement_optimality_test.dart
git commit -m "feat: exact minimum-transaction settlement via max zero-sum partition"
```

---

## Task 3: Random optimality + conservation verification harness

**Files:**
- Modify: `test/settlement_optimality_test.dart`

Adds independent brute-force and greedy references and a randomized property test, so the exact solver is checked against the true optimum across many cases (not just room 8067).

- [ ] **Step 1: Add reference helpers + the property test**

In `test/settlement_optimality_test.dart`, add `import 'dart:math';` at the top (below the existing imports), then add these top-level reference functions above `void main()`:

```dart
/// Independent brute-force minimum: n - (max zero-sum groups). Separate
/// implementation from production, so it's a real cross-check.
int bruteForceMinTransfers(List<int> nets) {
  final nz = [for (final x in nets) if (x != 0) x];
  if (nz.isEmpty) return 0;
  return nz.length - _maxGroups(nz);
}

int _maxGroups(List<int> vals) {
  if (vals.isEmpty) return 0;
  final n = vals.length;
  final full = (1 << n) - 1;
  var best = 0;
  for (var mask = 1; mask <= full; mask++) {
    if ((mask & 1) == 0) continue;
    var sum = 0;
    for (var i = 0; i < n; i++) {
      if ((mask >> i) & 1 == 1) sum += vals[i];
    }
    if (sum != 0) continue;
    final rest = <int>[];
    for (var i = 0; i < n; i++) {
      if ((mask >> i) & 1 == 0) rest.add(vals[i]);
    }
    final groups = 1 + _maxGroups(rest);
    if (groups > best) best = groups;
  }
  return best;
}

/// A plain greedy count (largest debtor vs largest creditor) used only as an
/// upper-bound sanity check (exact must never exceed it).
int greedyTransferCount(List<int> nets) {
  final losers = [for (final x in nets) if (x < 0) -x]..sort((a, b) => b - a);
  final winners = [for (final x in nets) if (x > 0) x]..sort((a, b) => b - a);
  var count = 0;
  var i = 0, j = 0;
  while (i < losers.length && j < winners.length) {
    final pay = losers[i] < winners[j] ? losers[i] : winners[j];
    losers[i] -= pay;
    winners[j] -= pay;
    count++;
    if (losers[i] == 0) i++;
    if (winners[j] == 0) j++;
  }
  return count;
}
```

Then add this test inside `main()` (after the room-8067 test):

```dart
  test('exact solver matches brute-force optimum, conserves, never beats by greedy', () {
    final rng = Random(42);
    for (var iter = 0; iter < 100; iter++) {
      final count = 2 + rng.nextInt(8); // 2..9 players
      final nets = <int>[];
      for (var i = 0; i < count - 1; i++) {
        nets.add(rng.nextInt(41) - 20); // -20..20
      }
      nets.add(-nets.fold<int>(0, (s, x) => s + x)); // force sum to zero
      if (nets.every((x) => x == 0)) continue; // skip the all-even case

      final netMap = {for (var i = 0; i < nets.length; i++) 'P$i': nets[i]};
      final result = computeSettlement(makeRoomFromNets(netMap)) as SettlementOk;

      expectConserves(result.transfers, netMap);
      expect(result.transfers.length, bruteForceMinTransfers(nets),
          reason: 'not optimal for nets=$nets');
      expect(result.transfers.length <= greedyTransferCount(nets), isTrue,
          reason: 'exact worse than greedy for nets=$nets');
    }
  });
```

- [ ] **Step 2: Run the optimality test file**

Run: `flutter test test/settlement_optimality_test.dart`
Expected: 2 tests pass (room 8067 + the property test).

- [ ] **Step 3: Run the full suite + analyze**

Run: `flutter test`
Expected: 41 tests pass.

Run: `flutter analyze`
Expected: 0 issues.

- [ ] **Step 4: Commit**

```bash
git add test/settlement_optimality_test.dart
git commit -m "test: random optimality + conservation harness for settlement"
```

---

## Final Verification Checklist

- [ ] `flutter analyze` — 0 errors, 0 warnings.
- [ ] `flutter test` — 41/41 pass.
- [ ] Room 8067 settles in exactly 7 transfers (was 9).
- [ ] Random property test confirms exact == brute-force optimum across 100 cases.
- [ ] Existing `settlement_test.dart` unchanged (or, if any expected transfer list was updated, it still conserves and the count did not increase).
- [ ] `git log --oneline` — one commit per task.

---

## Notes / limits

- **Worst-case runtime:** the partition search is exponential; with the upper-bound prune it is instant for realistic tables (≤ ~12 players) and acceptable through ~15. Per the approved spec there is no artificial cap. A bitmask uses `1 << n`, so groups beyond ~62 players would overflow — far outside any real session.
- **Integer cents:** all zero-sum reasoning runs in cents (`(net*100).round()`), so float equality never bites. Displayed/transferred amounts are exact 2-decimal dollars as before.
- **No other layers change:** the embedded server and UI read transfers from the repo's settlement, so they get the minimized result automatically.
