import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/result_view.dart';

Player _p(String n, int buyIns, int chips) =>
    Player(name: n, joinedAt: DateTime(2026))
      ..submission = PlayerSubmission(
          buyInCount: buyIns, remainingChips: chips, submittedAt: DateTime(2026));

Room _settled(List<Player> players, List<Transfer> transfers) => Room(
      code: '6586',
      createdAt: DateTime(2026, 5, 24, 21, 47),
      status: RoomStatus.settled,
      config: const RoomConfig(
          startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar),
      players: players,
      settlement: Settlement(transfers: transfers),
    );

void main() {
  test('summarizes winner, biggest loss, pot, counts', () {
    final room = _settled(
      [_p('William', 1, 1800), _p('Jake', 1, 0), _p('Mia', 1, 1200)],
      const [Transfer(from: 'Jake', to: 'William', amount: 16)],
    );
    final s = resultSummary(room);
    expect(s.allSquare, isFalse);
    expect(s.winner!.name, 'William');
    expect(s.biggestLoss!.name, 'Jake');
    expect(s.playerCount, 3);
    expect(s.transferCount, 1);
    expect(s.potChips, 3000);
    expect(s.potMoney, 60);
    expect(s.mostBuyIns, 1);
  });

  test('allSquare when there are no transfers', () {
    final room = _settled([_p('A', 1, 1000), _p('B', 1, 1000)], const []);
    final s = resultSummary(room);
    expect(s.allSquare, isTrue);
    expect(s.winner, isNull);
    expect(s.biggestLoss, isNull);
  });
}
