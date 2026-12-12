import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/room_store.dart';

class FakeStore implements RoomStore {
  final Map<String, Room> rooms = <String, Room>{};
  @override
  Future<List<Room>> loadSettledRooms() async => rooms.values.toList();
  @override
  Future<Room?> loadActiveRoom() async => null;
  @override
  Future<void> saveRoom(Room room) async => rooms[room.id] = room;
  @override
  Future<void> markSettled(Room room) async => rooms[room.id] = room;
  @override
  Future<void> deleteRoom(String id) async => rooms.remove(id);
  @override
  Future<void> migrateLegacy() async {}
  @override
  Future<Set<String>> openRoomCodes() async => <String>{};
}

Room game(String id,
    {int revision = 0, bool? addToGroup, DateTime? settledAt}) {
  final r = Room(
    id: id,
    revision: revision,
    code: id.toUpperCase(),
    createdAt: DateTime.utc(2026, 12, 1, 20),
    status: RoomStatus.settled,
    settledAt: settledAt ?? DateTime.utc(2026, 12, 2),
    addToGroup: addToGroup,
    config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar),
    players: <Player>[
      Player(
          name: 'Ann',
          joinedAt: DateTime.utc(2026, 12, 1),
          submission: PlayerSubmission(
              buyInCount: 1,
              remainingChips: 120,
              submittedAt: DateTime.utc(2026, 12, 1))),
      Player(
          name: 'Bob',
          joinedAt: DateTime.utc(2026, 12, 1),
          submission: PlayerSubmission(
              buyInCount: 1,
              remainingChips: 80,
              submittedAt: DateTime.utc(2026, 12, 1))),
      Player(
          name: 'Cy',
          joinedAt: DateTime.utc(2026, 12, 1),
          submission: PlayerSubmission(
              buyInCount: 0,
              remainingChips: 0,
              submittedAt: DateTime.utc(2026, 12, 1),
              markedAbsent: true)),
      Player(name: 'Di', joinedAt: DateTime.utc(2026, 12, 1)),
    ],
  );
  r.settlement = Settlement(
      transfers: <Transfer>[],
      netsCents: <String, int>{'Ann': 200, 'Bob': -200});
  return r;
}
