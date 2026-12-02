import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/result_view.dart';

Room makeSettledRoom() {
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  final room = Room(
    code: '1234',
    createdAt: epoch,
    status: RoomStatus.settled,
    config: const RoomConfig(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    ),
    players: [
      Player(
        name: 'A',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 1500, submittedAt: epoch),
      ),
      Player(
        name: 'B',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 500, submittedAt: epoch),
      ),
      Player(
        name: 'C',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 0,
            remainingChips: 0,
            submittedAt: epoch,
            markedAbsent: true),
      ),
      Player(name: 'D', joinedAt: epoch), // no submission
    ],
  );
  room.settlement = const Settlement(
    transfers: [Transfer(from: 'B', to: 'A', amount: 10.0)],
  );
  return room;
}

void main() {
  group('buildResultCards', () {
    test('excludes absent and not-submitted players', () {
      final cards = buildResultCards(makeSettledRoom());
      expect(cards.map((c) => c.name), ['A', 'B']);
    });

    test('computes net money rounded to 2 decimals', () {
      final cards = buildResultCards(makeSettledRoom());
      expect(cards[0].netMoney, 10.0); // (1500-1000)/50
      expect(cards[1].netMoney, -10.0); // (500-1000)/50
    });

    test('carries buyInCount from the submission', () {
      final epoch = DateTime.fromMillisecondsSinceEpoch(0);
      final room = Room(
        code: '1234',
        createdAt: epoch,
        status: RoomStatus.settled,
        config: const RoomConfig(
          startingAmount: 1000,
          chipsPerUnit: 50,
          currencySymbol: CurrencySymbol.dollar,
        ),
        players: [
          Player(
            name: 'A',
            joinedAt: epoch,
            submission: PlayerSubmission(
                buyInCount: 3, remainingChips: 1000, submittedAt: epoch),
          ),
        ],
      );
      expect(buildResultCards(room).single.buyInCount, 3);
    });

    test('sorts by net descending', () {
      final cards = buildResultCards(makeSettledRoom());
      expect(cards.first.name, 'A');
      expect(cards.last.name, 'B');
    });

    test('partitions transfers into paying and receiving', () {
      final cards = buildResultCards(makeSettledRoom());
      final a = cards.firstWhere((c) => c.name == 'A');
      final b = cards.firstWhere((c) => c.name == 'B');
      expect(a.receiving, [const Transfer(from: 'B', to: 'A', amount: 10.0)]);
      expect(a.paying, isEmpty);
      expect(b.paying, [const Transfer(from: 'B', to: 'A', amount: 10.0)]);
      expect(b.receiving, isEmpty);
    });

    test('rounds net money to 2 decimals', () {
      final epoch = DateTime.fromMillisecondsSinceEpoch(0);
      final room = Room(
        code: '1234',
        createdAt: epoch,
        status: RoomStatus.settled,
        config: const RoomConfig(
          startingAmount: 1000,
          chipsPerUnit: 3,
          currencySymbol: CurrencySymbol.dollar,
        ),
        players: [
          Player(
            name: 'A',
            joinedAt: epoch,
            submission: PlayerSubmission(
                buyInCount: 1, remainingChips: 1037, submittedAt: epoch),
          ),
        ],
      );
      // (1037 - 1000) / 3 = 12.3333... -> rounds to 12.33
      final cards = buildResultCards(room);
      expect(cards.single.netMoney, 12.33);
    });
  });
}
