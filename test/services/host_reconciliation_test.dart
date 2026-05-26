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
      _p('A', buyIns: 1, chips: 1500),
      _p('B', buyIns: 1, chips: 500),
      _p('C', buyIns: 1, chips: 0, absent: true),
      _p('D'),
    ]);
    final rec = hostReconciliation(r);
    expect(rec.expectedChips, 2000);
    expect(rec.enteredChips, 2000);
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
