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
