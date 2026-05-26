import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/services/settlement.dart';

void main() {
  test('non-whole chips-per-unit settles to exact cents', () {
    final room = Room(
      code: '1234',
      createdAt: DateTime.now(),
      status: RoomStatus.open,
      config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 1000 / 30, // double => 33.333...
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: [
        Player(name: 'A', joinedAt: DateTime.now())
          ..submission = PlayerSubmission(
            buyInCount: 1,
            remainingChips: 1500,
            submittedAt: DateTime.now(),
          ),
        Player(name: 'B', joinedAt: DateTime.now())
          ..submission = PlayerSubmission(
            buyInCount: 1,
            remainingChips: 500,
            submittedAt: DateTime.now(),
          ),
      ],
    );
    final result = computeSettlement(room) as SettlementOk;
    expect(result.transfers.length, 1);
    expect(result.transfers.first.amount, 15.0); // 500 chips / 33.333 = $15.00
    expect(result.transfers.first.from, 'B');
    expect(result.transfers.first.to, 'A');
  });
}
