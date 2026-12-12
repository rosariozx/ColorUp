import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '_group_fixtures.dart';

void main() {
  test('settled-change callback fires on updateSettled and replaceSettled',
      () async {
    var n = 0;
    final repo = RoomRepository(onSettledChanged: () => n++);
    final room = game('g1');
    await repo.updateSettled(room, (r) => r.config = r.config);
    expect(n, 1);
    final Room result =
        await repo.replaceSettled(original: room, edited: game('g1'));
    expect(n, 2);
    expect(result.revision, 2);
  });

  test('settleRoom fires the callback', () async {
    var n = 0;
    final repo = RoomRepository(onSettledChanged: () => n++);
    final open = game('g1')
      ..status = RoomStatus.open
      ..settlement = null
      ..settledAt = null;
    open.players[0].submission = PlayerSubmission(
        buyInCount: 1,
        remainingChips: 1100,
        submittedAt: DateTime.utc(2026, 12, 1));
    open.players[1].submission = PlayerSubmission(
        buyInCount: 1,
        remainingChips: 900,
        submittedAt: DateTime.utc(2026, 12, 1));
    repo.hydrate(open);
    await repo.settleRoom(code: open.code, override: true);
    expect(n, 1);
  });

  test('a throwing callback never reaches the caller', () async {
    final repo = RoomRepository(onSettledChanged: () => throw StateError('x'));
    await repo.updateSettled(game('g1'), (_) {});
  });
}
