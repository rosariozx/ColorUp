import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/services/room_store.dart';

class FakeRoomStore implements RoomStore {
  final List<String> saveCalls = <String>[];
  final List<String> settledCalls = <String>[];
  final List<String> deleteCalls = <String>[];

  @override
  Future<Room?> loadActiveRoom() async => null;

  @override
  Future<List<Room>> loadSettledRooms() async => <Room>[];

  @override
  Future<void> saveRoom(Room room) async {
    saveCalls.add(room.code);
  }

  @override
  Future<void> markSettled(Room room) async {
    settledCalls.add(room.code);
  }

  @override
  Future<void> deleteRoom(String id) async {
    deleteCalls.add(id);
  }

  @override
  Future<void> migrateLegacy() async {}

  Set<String> openCodes = <String>{};

  @override
  Future<Set<String>> openRoomCodes() async => openCodes;
}

void main() {
  test('createRoom writes through to store', () async {
    final fake = FakeRoomStore();
    final repo = RoomRepository(store: fake);
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    expect(fake.saveCalls, <String>[code]);
  });

  test('joinRoom + submit each persist', () async {
    final fake = FakeRoomStore();
    final repo = RoomRepository(store: fake);
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'Alice');
    await repo.submitPlayer(
      code: code,
      name: 'Alice',
      buyInCount: 1,
      remainingChips: 1500,
    );
    expect(fake.saveCalls.length, 3); // create + join + submit
  });

  test('settle calls markSettled and stamps settledAt', () async {
    final fake = FakeRoomStore();
    final repo = RoomRepository(store: fake);
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'Alice');
    await repo.joinRoom(code: code, name: 'Bob');
    await repo.submitPlayer(
      code: code,
      name: 'Alice',
      buyInCount: 1,
      remainingChips: 1500,
    );
    await repo.submitPlayer(
      code: code,
      name: 'Bob',
      buyInCount: 1,
      remainingChips: 500,
    );
    await repo.settleRoom(code: code);
    expect(fake.settledCalls, <String>[code]);
    expect(repo.snapshot(code)!.settledAt, isNotNull);
  });

  test('removeRoom calls deleteRoom on the store', () async {
    final fake = FakeRoomStore();
    final repo = RoomRepository(store: fake);
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    final id = repo.snapshot(code)!.id;
    await repo.removeRoom(code);
    expect(fake.deleteCalls, <String>[id]);
  });

  test('createRoom avoids an open room\'s code', () async {
    final fake = FakeRoomStore();
    // Seed so the first generated code is taken: block every code but ensure
    // the result is never in the blocked set by blocking a large range.
    final repo = RoomRepository(rng: Random(1), store: fake);
    final first = await RoomRepository(rng: Random(1)).createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar);
    fake.openCodes = <String>{first};
    final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar);
    expect(code, isNot(first));
  });
}
