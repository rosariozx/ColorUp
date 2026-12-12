import 'package:colorup/models/room.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'group_sync_test.dart' show game;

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

  test('a throwing callback never reaches the caller', () async {
    final repo = RoomRepository(onSettledChanged: () => throw StateError('x'));
    await repo.updateSettled(game('g1'), (_) {});
  });
}
