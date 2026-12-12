import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/edit_draft.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/services/room_store.dart';

class RecordingStore implements RoomStore {
  final List<Room> saved = <Room>[];
  final List<String> settled = <String>[];
  final List<String> deleted = <String>[];
  @override
  Future<Room?> loadActiveRoom() async => null;
  @override
  Future<List<Room>> loadSettledRooms() async => <Room>[];
  @override
  Future<void> saveRoom(Room room) async => saved.add(room);
  @override
  Future<void> markSettled(Room room) async => settled.add(room.code);
  @override
  Future<void> deleteRoom(String id) async => deleted.add(id);

  @override
  Future<void> migrateLegacy() async {}

  @override
  Future<Set<String>> openRoomCodes() async => <String>{};
}

Room makeSettled(String code, DateTime created) {
  final r = Room(
    code: code,
    createdAt: created,
    status: RoomStatus.settled,
    settledAt: created.add(const Duration(hours: 3)),
    config: const RoomConfig(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.euro,
      hostLocale: 'en',
    ),
    players: <Player>[
      Player(
          name: 'Alice',
          joinedAt: created,
          joinedFromBrowser: true,
          formerNames: ['Al'],
          submission: PlayerSubmission(
              buyInCount: 1, remainingChips: 1500, submittedAt: created)),
      Player(
          name: 'Bob',
          joinedAt: created,
          submission: PlayerSubmission(
              buyInCount: 1, remainingChips: 500, submittedAt: created)),
    ],
  );
  r.settlement = const Settlement(
      transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)]);
  return r;
}

Future<Room> editAndSettle(Room original) async {
  final draft = EditDraft.from(original);
  await draft.repo.submitPlayer(
      code: draft.code, name: 'Alice', buyInCount: 1, remainingChips: 1800);
  await draft.repo.submitPlayer(
      code: draft.code, name: 'Bob', buyInCount: 1, remainingChips: 200);
  await draft.repo.settleRoom(code: draft.code);
  return draft.repo.snapshot(draft.code)!;
}

void main() {
  final created = DateTime.utc(2026, 5, 30, 19);

  test('replaces an in-memory game, keeping code, dates and config', () async {
    final store = RecordingStore();
    final repo = RoomRepository(store: store);
    final original = makeSettled('1234', created);
    repo.hydrate(original);

    final edited = await editAndSettle(original);
    final result = await repo.replaceSettled(original: original, edited: edited);

    expect(result.code, '1234');
    expect(result.status, RoomStatus.settled);
    expect(result.createdAt.isAtSameMomentAs(created), isTrue);
    expect(result.settledAt!.isAtSameMomentAs(original.settledAt!), isTrue);
    expect(result.config.currencySymbol, CurrencySymbol.euro);
    expect(result.config.hostLocale, 'en');
    expect(result.players[0].submission!.remainingChips, 1800);
    expect(result.players[0].joinedFromBrowser, isTrue);
    expect(result.players[0].formerNames, ['Al']);
    expect(result.settlement!.transfers.single.amount, 16.0);
    expect(identical(repo.snapshot('1234'), result), isTrue);
    expect(store.saved.single.code, '1234');
    expect(store.settled, isEmpty);
    expect(store.deleted, isEmpty);
  });

  test('replaceSettled keeps id and increments revision', () async {
    final store = RecordingStore();
    final repo = RoomRepository(store: store);
    final original = makeSettled('1234', created);
    original.revision = 3;
    repo.hydrate(original);
    final edited = await editAndSettle(original);
    final result = await repo.replaceSettled(original: original, edited: edited);
    expect(result.id, original.id);
    expect(result.revision, 4);
    expect(store.saved.single.revision, 4);
  });

  test('changing currency after settle increments revision', () async {
    final store = RecordingStore();
    final repo = RoomRepository(store: store);
    final room = makeSettled('1234', created);
    repo.hydrate(room);
    await repo.updateRoomCurrency(code: '1234', symbol: CurrencySymbol.dollar);
    expect(repo.snapshot('1234')!.revision, 1);
    expect(repo.snapshot('1234')!.config.currencySymbol, CurrencySymbol.dollar);
    expect(store.saved.single.revision, 1);
  });

  test('currency change on an open room does not bump revision', () async {
    final store = RecordingStore();
    final repo = RoomRepository(store: store);
    final room = makeSettled('1234', created)
      ..status = RoomStatus.open
      ..settlement = null;
    repo.hydrate(room);
    await repo.updateRoomCurrency(code: '1234', symbol: CurrencySymbol.dollar);
    expect(room.revision, 0);
  });

  test('works for a history game that is only on disk', () async {
    final store = RecordingStore();
    final repo = RoomRepository(store: store);
    final original = makeSettled('5678', created);

    final edited = await editAndSettle(original);
    final result = await repo.replaceSettled(original: original, edited: edited);

    expect(result.players[1].submission!.remainingChips, 200);
    expect(result.settledAt!.isAtSameMomentAs(original.settledAt!), isTrue);
    expect(repo.snapshot('5678'), isNull);
    expect(store.saved.single.status, RoomStatus.settled);
  });

  test('refuses when a different game now holds the code', () async {
    final store = RecordingStore();
    final repo = RoomRepository(store: store);
    final active = Room(
      id: 'other-game',
      code: '1234',
      createdAt: created.add(const Duration(days: 2)),
      status: RoomStatus.open,
      config: const RoomConfig(
          startingAmount: 500,
          chipsPerUnit: 10,
          currencySymbol: CurrencySymbol.dollar),
      players: <Player>[],
    );
    repo.hydrate(active);
    final original = makeSettled('1234', created);

    final edited = await editAndSettle(original);
    await expectLater(
      repo.replaceSettled(original: original, edited: edited),
      throwsA(isA<RoomError>()),
    );
    expect(identical(repo.snapshot('1234'), active), isTrue);
    expect(active.status, RoomStatus.open);
    expect(store.saved, isEmpty);
  });
}
