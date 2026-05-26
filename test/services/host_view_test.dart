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
    expect(names, <String>['Waiting', 'Submitted', 'Absent']);
  });

  test('submissionProgress counts active submissions among non-absent, non-host', () {
    final r = _room([
      _p('Host', submitted: true),
      _p('A', submitted: true),
      _p('B'),
      _p('C', submitted: true, absent: true),
    ]);
    final prog = submissionProgress(r, hostName: 'Host');
    expect(prog.entered, 1);
    expect(prog.active, 2);
  });
}
