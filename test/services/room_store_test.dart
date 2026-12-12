import 'dart:convert';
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
    await store.deleteRoom(r.id);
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

  Future<void> writeLegacy(String name, Room r) async {
    await Directory('${tmpDir.path}/rooms').create(recursive: true);
    await File('${tmpDir.path}/rooms/$name')
        .writeAsString(jsonEncode(r.toJson()));
  }

  Room game(String code, DateTime t, {bool settled = true}) => Room(
        code: code,
        createdAt: t,
        status: settled ? RoomStatus.settled : RoomStatus.open,
        settledAt: settled ? t.add(const Duration(hours: 1)) : null,
        config: const RoomConfig(
          startingAmount: 1000,
          chipsPerUnit: 50,
          currencySymbol: CurrencySymbol.dollar,
        ),
        players: <Player>[Player(name: 'Solo', joinedAt: t)],
        settlement: settled ? const Settlement(transfers: <Transfer>[]) : null,
      );

  test('two settled games with the same code are both kept', () async {
    final store = RoomStore.create();
    await store.saveRoom(game('1111', DateTime.utc(2026, 1, 1)));
    await store.saveRoom(game('1111', DateTime.utc(2026, 2, 1)));
    expect((await store.loadSettledRooms()).length, 2);
  });

  test('migration is idempotent', () async {
    final store = RoomStore.create();
    final r = game('1111', DateTime.utc(2026, 1, 1));
    await writeLegacy('1111.json', r);
    await store.migrateLegacy();
    await store.migrateLegacy();
    final names = Directory('${tmpDir.path}/rooms')
        .listSync()
        .map((e) => e.uri.pathSegments.last)
        .toList();
    expect(names, <String>['${r.id}.json']);
    expect((await store.loadSettledRooms()).single.id, r.id);
  });

  test('migration keeps the active room resumable', () async {
    final store = RoomStore.create();
    final r = game('2222', DateTime.utc(2026, 1, 1), settled: false);
    await writeLegacy('2222.json', r);
    await File('${tmpDir.path}/rooms/active').writeAsString('2222');
    await store.migrateLegacy();
    final loaded = await store.loadActiveRoom();
    expect(loaded?.code, '2222');
    expect(loaded?.id, r.id);
  });

  test('corrupt legacy file is skipped and left in place', () async {
    final store = RoomStore.create();
    await Directory('${tmpDir.path}/rooms').create(recursive: true);
    final bad = File('${tmpDir.path}/rooms/3333.json');
    await bad.writeAsString('{not valid');
    await store.migrateLegacy();
    expect(bad.existsSync(), isTrue);
  });

  test('legacy and new file for the same game → one game', () async {
    final store = RoomStore.create();
    final r = game('4444', DateTime.utc(2026, 1, 1));
    await writeLegacy('4444.json', r);
    final newer = game('4444', DateTime.utc(2026, 1, 1))..revision = 7;
    await writeLegacy('${r.id}.json', newer);
    await store.migrateLegacy();
    final list = await store.loadSettledRooms();
    expect(list.length, 1);
    expect(list.single.revision, 7);
    expect(File('${tmpDir.path}/rooms/4444.json').existsSync(), isFalse);
  });

  test('corrupt existing target: legacy content survives', () async {
    final store = RoomStore.create();
    final r = game('5555', DateTime.utc(2026, 1, 1));
    await writeLegacy('5555.json', r);
    await File('${tmpDir.path}/rooms/${r.id}.json').writeAsString('{"par');
    await store.migrateLegacy();
    expect(File('${tmpDir.path}/rooms/5555.json').existsSync(), isFalse);
    final list = await store.loadSettledRooms();
    expect(list.single.id, r.id);
    expect(list.single.code, '5555');
  });

  test('non-UUID id: file kept', () async {
    final store = RoomStore.create();
    final r = Room(
      id: 'not-a-uuid',
      code: '6666',
      createdAt: DateTime.utc(2026, 1, 1),
      status: RoomStatus.settled,
      settledAt: DateTime.utc(2026, 1, 2),
      config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: <Player>[],
      settlement: const Settlement(transfers: <Transfer>[]),
    );
    await writeLegacy('6666.json', r);
    await store.migrateLegacy();
    expect(File('${tmpDir.path}/rooms/6666.json').existsSync(), isTrue);
  });

  test('active pointer already holding an id is unchanged', () async {
    final store = RoomStore.create();
    final r = game('7777', DateTime.utc(2026, 1, 1), settled: false);
    await store.saveRoom(r);
    await store.migrateLegacy();
    expect(File('${tmpDir.path}/rooms/active').readAsStringSync(), r.id);
  });

  test('unresolvable code pointer is deleted', () async {
    final store = RoomStore.create();
    await Directory('${tmpDir.path}/rooms').create(recursive: true);
    final ptr = File('${tmpDir.path}/rooms/active')
      ..writeAsStringSync('8888');
    await store.migrateLegacy();
    expect(ptr.existsSync(), isFalse);
  });
}
