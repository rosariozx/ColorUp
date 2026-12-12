import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/services/settlement.dart';

Room makeRoom(
  List<({String name, int buyIns, int remaining, bool absent})> players, {
  int startingAmount = 1000,
  int chipsPerUnit = 50,
}) {
  return Room(
    code: '0000',
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    status: RoomStatus.open,
    config: RoomConfig(
      startingAmount: startingAmount,
      chipsPerUnit: chipsPerUnit.toDouble(),
      currencySymbol: CurrencySymbol.dollar,
    ),
    players: players.map((p) {
      return Player(
        name: p.name,
        joinedAt: DateTime.fromMillisecondsSinceEpoch(0),
        submission: PlayerSubmission(
          buyInCount: p.buyIns,
          remainingChips: p.remaining,
          submittedAt: DateTime.fromMillisecondsSinceEpoch(0),
          markedAbsent: p.absent,
        ),
      );
    }).toList(),
  );
}

void main() {
  group('computeSettlement', () {
    test('returns empty transfers when everyone breaks even', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1000, absent: false),
        (name: 'B', buyIns: 1, remaining: 1000, absent: false),
      ]);
      final result = computeSettlement(r);
      expect(result, isA<SettlementOk>());
      expect((result as SettlementOk).transfers, isEmpty);
    });

    test('produces a single transfer for two-player offsetting nets', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1500, absent: false),
        (name: 'B', buyIns: 1, remaining: 500, absent: false),
      ]);
      final result = computeSettlement(r) as SettlementOk;
      expect(result.transfers, [
        const Transfer(from: 'B', to: 'A', amount: 10.0),
      ]);
    });

    test('minimizes transfers across 4 players', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1800, absent: false),
        (name: 'B', buyIns: 1, remaining: 400, absent: false),
        (name: 'C', buyIns: 1, remaining: 1200, absent: false),
        (name: 'D', buyIns: 1, remaining: 600, absent: false),
      ]);
      final result = computeSettlement(r) as SettlementOk;
      expect(result.transfers, [
        const Transfer(from: 'B', to: 'A', amount: 12.0),
        const Transfer(from: 'D', to: 'A', amount: 4.0),
        const Transfer(from: 'D', to: 'C', amount: 4.0),
      ]);
    });

    test('rejects fewer than 2 active players', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1000, absent: false),
      ]);
      final result = computeSettlement(r);
      expect(result, isA<SettlementErrorNotEnoughPlayers>());
    });

    test('excludes absent players', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1500, absent: false),
        (name: 'B', buyIns: 1, remaining: 500, absent: false),
        (name: 'C', buyIns: 0, remaining: 0, absent: true),
      ]);
      final result = computeSettlement(r) as SettlementOk;
      expect(result.transfers, [const Transfer(from: 'B', to: 'A', amount: 10.0)]);
    });

    test('rejects when conservation fails without override', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1500, absent: false),
        (name: 'B', buyIns: 1, remaining: 400, absent: false), // off by 100
      ]);
      final result = computeSettlement(r);
      expect(result, isA<SettlementErrorConservation>());
      expect((result as SettlementErrorConservation).delta, -100);
    });

    test('rejects override when delta >= threshold', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1500, absent: false),
        (name: 'B', buyIns: 1, remaining: 495, absent: false), // off by 5
      ]);
      final result = computeSettlement(r, override: true);
      expect(result, isA<SettlementErrorConservation>());
    });

    test('accepts override when delta < threshold', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1500, absent: false),
        (name: 'B', buyIns: 1, remaining: 497, absent: false), // off by 3
      ]);
      final result = computeSettlement(r, override: true) as SettlementOk;
      expect(result.adjustmentChips, 3);
    });

    test('produces deterministic order for ties', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1500, absent: false),
        (name: 'B', buyIns: 1, remaining: 500, absent: false),
        (name: 'C', buyIns: 1, remaining: 1500, absent: false),
        (name: 'D', buyIns: 1, remaining: 500, absent: false),
      ]);
      final result = computeSettlement(r) as SettlementOk;
      expect(result.transfers, [
        const Transfer(from: 'B', to: 'A', amount: 10.0),
        const Transfer(from: 'D', to: 'C', amount: 10.0),
      ]);
    });

    test('absorbs penny rounding residual', () {
      final r = makeRoom(
        [
          (name: 'A', buyIns: 1, remaining: 1100, absent: false),
          (name: 'B', buyIns: 1, remaining: 1100, absent: false),
          (name: 'C', buyIns: 1, remaining: 800, absent: false),
        ],
        chipsPerUnit: 3,
      );
      final result = computeSettlement(r) as SettlementOk;
      // Credits must net to zero exactly after rounding absorption
      final credits = <String, double>{};
      for (final t in result.transfers) {
        credits[t.from] = (credits[t.from] ?? 0) - t.amount;
        credits[t.to] = (credits[t.to] ?? 0) + t.amount;
      }
      final sum = credits.values.fold<double>(0, (s, v) => s + v);
      expect((sum * 100).round() / 100, 0);
    });

    test('netsCents holds the final nets, including a 3-chip override', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1500, absent: false),
        (name: 'B', buyIns: 1, remaining: 497, absent: false),
      ]);
      final result = computeSettlement(r, override: true) as SettlementOk;
      // delta -3 spread: A 1501.5-1000, B 498.5-1000 -> +/-10.03
      expect(result.netsCents, {'A': 1003, 'B': -1003});
    });

    test('netsCents absorbs a rounding residual and sums to 0', () {
      final r = makeRoom([
        (name: 'A', buyIns: 1, remaining: 1100, absent: false),
        (name: 'B', buyIns: 1, remaining: 950, absent: false),
        (name: 'C', buyIns: 1, remaining: 950, absent: false),
      ], chipsPerUnit: 3);
      final result = computeSettlement(r) as SettlementOk;
      expect(result.netsCents.values.fold<int>(0, (a, b) => a + b), 0);
      expect(result.netsCents.keys, ['A', 'B', 'C']);
      expect(result.netsCents, {'A': 3334, 'B': -1667, 'C': -1667});
    });
  });
}
