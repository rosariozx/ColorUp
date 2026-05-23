import 'dart:math';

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

  test('exact solver matches brute-force optimum, conserves, never beaten by greedy', () {
    final rng = Random(42);
    for (var iter = 0; iter < 100; iter++) {
      final count = 2 + rng.nextInt(9); // 2..10 players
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

  test('override miscount is absorbed before partitioning', () {
    // Off by 4 chips (delta < threshold). With override the per-player
    // absorption (+1 each) runs BEFORE the partition; resulting nets must
    // still conserve through the minimized transfers.
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    Player p(String name, int remaining) => Player(
          name: name,
          joinedAt: epoch,
          submission: PlayerSubmission(
            buyInCount: 1,
            remainingChips: remaining,
            submittedAt: epoch,
          ),
        );
    // startingAmount 100, chipsPerUnit 1, buyIns 1 → chipsIn 100.
    // remaining sums to 396 (totalIn 400 → delta -4). After +1 each, nets:
    // A +31, B +21, C -19, D -33.
    final room = Room(
      code: '0000',
      createdAt: epoch,
      status: RoomStatus.open,
      config: const RoomConfig(
        startingAmount: 100,
        chipsPerUnit: 1,
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: [p('A', 130), p('B', 120), p('C', 80), p('D', 66)],
    );

    final result = computeSettlement(room, override: true) as SettlementOk;
    expect(result.adjustmentChips, 4);
    expectConserves(result.transfers, {'A': 31, 'B': 21, 'C': -19, 'D': -33});
  });
}
