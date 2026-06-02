import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/room_store.dart';

void main() {
  late Directory tmpDir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tmpDir = await Directory.systemTemp.createTemp('room_store_test_');
    // Hijack path_provider so getApplicationDocumentsDirectory returns tmpDir.
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return tmpDir.path;
      }
      return null;
    });
  });

  tearDown(() async {
    if (tmpDir.existsSync()) {
      await tmpDir.delete(recursive: true);
    }
  });

  Room buildRoom(String code, {bool settled = false}) {
    final t = DateTime.utc(2026, 5, 30, 14, 32);
    final r = Room(
      code: code,
      createdAt: t,
      status: settled ? RoomStatus.settled : RoomStatus.open,
      settledAt: settled ? t.add(const Duration(hours: 2)) : null,
      config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: <Player>[Player(name: 'Solo', joinedAt: t)],
    );
    if (settled) {
      r.settlement = const Settlement(transfers: <Transfer>[]);
    }
    return r;
  }

  test('saveRoom + loadActiveRoom round-trip for open room', () async {
    final store = RoomStore.create();
    final r = buildRoom('1234');
    await store.saveRoom(r);
    final loaded = await store.loadActiveRoom();
    expect(loaded, isNotNull);
    expect(loaded!.code, '1234');
    expect(loaded.status, RoomStatus.open);
  });

  test('markSettled clears the active pointer', () async {
    final store = RoomStore.create();
    final r = buildRoom('1234');
    await store.saveRoom(r);
    expect(await store.loadActiveRoom(), isNotNull);

    final settled = buildRoom('1234', settled: true);
    await store.markSettled(settled);
    expect(await store.loadActiveRoom(), isNull);
    final list = await store.loadSettledRooms();
    expect(list.single.code, '1234');
  });

  test('loadSettledRooms sorts by settledAt desc', () async {
    final store = RoomStore.create();
    final older = buildRoom('1111', settled: true);
    older.settledAt = DateTime.utc(2026, 5, 1);
    final newer = buildRoom('2222', settled: true);
    newer.settledAt = DateTime.utc(2026, 5, 30);
    await store.saveRoom(older);
    await store.saveRoom(newer);
    final list = await store.loadSettledRooms();
    expect(list.map((r) => r.code).toList(), <String>['2222', '1111']);
  });

  test('deleteRoom removes the file', () async {
    final store = RoomStore.create();
    final r = buildRoom('1234', settled: true);
    await store.saveRoom(r);
    expect((await store.loadSettledRooms()).length, 1);
    await store.deleteRoom('1234');
    expect((await store.loadSettledRooms()), isEmpty);
  });

  test('corrupt JSON file is skipped, not crashed', () async {
    final store = RoomStore.create();
    await Directory('${tmpDir.path}/rooms').create();
    await File('${tmpDir.path}/rooms/bad.json').writeAsString('{not valid');
    final list = await store.loadSettledRooms();
    expect(list, isEmpty);
  });

  test('active pointer to a missing file returns null', () async {
    final store = RoomStore.create();
    await Directory('${tmpDir.path}/rooms').create();
    await File('${tmpDir.path}/rooms/active').writeAsString('9999');
    final loaded = await store.loadActiveRoom();
    expect(loaded, isNull);
  });
}
