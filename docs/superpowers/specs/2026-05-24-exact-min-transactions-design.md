# ColorUp — exact minimum-transaction settlement

**Status:** Design approved 2026-05-24.

## Problem

The settlement algorithm currently uses a greedy "largest-creditor ↔ largest-debtor" match. It produces at most `n − 1` transfers for `n` non-zero players and is optimal in many cases, but it is **not** guaranteed minimal. A real game (room 8067, 10 players) settled in **9** transfers when the true minimum is **7** — greedy left small remainders that chained into extra hops instead of recognizing clean zero-sum subgroups (e.g. Weihang −7 exactly cancels Jimmy +7; Jake −20 = Xiaoxiao +15 + Zhuoxi +5).

We want the **provable minimum** number of transfers. Player counts are tiny (a poker table, realistically ≤ 10), so an exact (exponential-worst-case) solver is affordable.

## Key fact

For a set of balances that sum to zero:

> **minimum transfers = n − k**, where `n` = number of non-zero players and `k` = the maximum number of disjoint subsets whose balances each sum to zero.

Finding `k` is NP-hard in general (subset partition), but trivial at poker-table sizes. Once the maximum zero-sum partition is known, settling each atomic group with any spanning method yields exactly `groupSize − 1` transfers, summing to `n − k`.

## Scope

In scope:
- Replace the transfer-generation step in `lib/services/settlement.dart` with: **max zero-sum partition → settle each group with the existing greedy**.
- Keep net computation, the conservation check, and the rounding-residual absorption **unchanged**.
- Deterministic output (stable across runs).
- A verification harness (random property tests + brute-force optimality comparison) and the room-8067 game frozen as a regression fixture.

Out of scope:
- No artificial player-count cap and no greedy fallback — exact always (user decision). The backtracking solver uses O(n) memory so "no cap" cannot OOM; it stays instant for realistic tables.
- No UI changes — the result shape is identical, just fewer transfers.
- No change to `lib/services/embedded_server.dart`: it renders display data via `buildResultCards`, and the actual transfers come from the repo's settlement, so the web result and the share image automatically get the improved settlement.
- No change to the conservation/override/adjustment logic.

## Algorithm

`computeSettlement(Room, {override})` keeps its current structure up to and including the per-player net computation and rounding-residual absorption. Only the final transfer-generation block changes.

1. **Nets → integer cents.** Each active player's net money is already rounded to 2 decimals (`_round2`). Convert to integer cents (`(net * 100).round()`) so zero-sum equality checks are exact — no floating-point equality. After residual absorption the cents sum to exactly 0.

2. **Drop zero-net players.** They never transact.

3. **Maximum zero-sum partition (backtracking).**
   - Sort the non-zero players by name (then by the existing index) for canonical, deterministic ordering.
   - Recursive search `maxPartition(remaining)`:
     - If `remaining` is empty, return `[]` (0 groups).
     - Let `p` = first player in `remaining`. Enumerate every subset `S ⊆ remaining` with `p ∈ S` and `sum(S) == 0`, in canonical order (increasing bitmask over the sorted list). For each such `S`, recurse on `remaining \ S` and take `[S] + maxPartition(rest)`. Choose the result with the most groups; on ties, the first found in canonical order.
     - `p` is always in exactly one group (the whole set sums to zero, so a containing zero-sum subset always exists — at minimum the entire `remaining`).
   - Pruning: shortcut exact pairs (a `+x` and a `−x`) as a guaranteed-good 2-element group; dedupe equal balances to avoid exploring identical subsets; stop expanding a branch once it cannot beat the best-known group count.

4. **Settle each group with the existing greedy.** For each group, split into losers/winners and run the current largest-creditor ↔ largest-debtor loop (with name tiebreaks) — extracted as `_greedyTransfers`. An atomic group of size `m` yields exactly `m − 1` transfers. Concatenate groups in canonical order.

Result: total transfers = `n − k` = provable minimum, deterministic.

## Determinism

- Players sorted by name (then original index) before partitioning.
- `maxPartition` returns the first maximum-group partition in canonical bitmask order.
- `_greedyTransfers` already breaks ties by name.
- Therefore identical input → identical transfer list every run. This matters for the test suite and for the reproducibility of the shared settlement image.

## Reuse / structure

- The current greedy loop is extracted into `List<Transfer> _greedyTransfers(List<_Balance> balances)` (or equivalent), operating on one group. It is called once per partition group.
- It remains reachable (library-private but exercised) so the verification harness can run full-set greedy for comparison.
- New private helpers in `settlement.dart`: `_maxZeroSumPartition(...)` and a cents conversion. No new public API; `computeSettlement` keeps its signature and `SettlementResult` shape.

## Files

Modified:
- `lib/services/settlement.dart` — replace the global greedy block with partition→per-group greedy; extract `_greedyTransfers`; add `_maxZeroSumPartition`.
- `test/settlement_test.dart` — update any expected transfer lists that encode a specific ordering greedy used to produce. Counts must not regress (greedy was already optimal on those small fixtures). Keep/extend conservation assertions.

New:
- `test/settlement_optimality_test.dart` — verification harness (below).

## Testing

**Existing `settlement_test.dart`:** all current behavioral cases must still pass. Where a test asserts an exact transfer list, update it to the new deterministic output if it changed, and confirm the new output still (a) conserves and (b) has ≤ the old count. The "deterministic tie order" and "two-player" cases should be unchanged.

**New `settlement_optimality_test.dart`:**
1. **Room 8067 fixture (the motivating case):** build the exact balances —
   winners Xiaoxiao +15, William +13, Jimmy +7, Zhuoxi +5, Tony +4, Jiaming +3;
   losers Jake −20, Amy −18, Weihang −7, Arrow −2 —
   run settlement, assert exactly **7** transfers and that applying them zeroes every net. (Greedy produced 9.)
2. **Conservation property test:** for many randomly generated zero-sum balance vectors (varied sizes up to ~12, varied magnitudes), assert the transfers zero out every player's net exactly.
3. **Optimality property test:** for each random case, compute the true minimum independently via a brute-force `n − k` (max zero-sum partition by exhaustive search) and assert the solver's transfer count equals it.
4. **No-worse-than-greedy:** assert the exact solver's count ≤ the full-set greedy count for every random case (sanity / documents the win).

Random generation: pick a small player count, assign random integer balances, adjust the last so the set sums to zero; skip degenerate all-zero cases. Use a seeded RNG for reproducibility.

`flutter analyze` 0/0 and `flutter test` fully green are required.

## Risks / notes

- **Worst-case runtime:** the partition search is exponential. With pruning it is instant for ≤ ~15 players; beyond that it could slow down. Accepted per the "exact always, no cap" decision — realistic tables are far below this. A guard can be added later if ever needed.
- **Float vs cents:** all zero-sum reasoning is done in integer cents to avoid equality drift. The displayed/transferred amounts convert back to dollars exactly (cents / 100).
- **Existing expected-output churn:** updating a few hard-coded transfer lists in `settlement_test.dart` is expected; the property tests are the durable guarantee going forward.
