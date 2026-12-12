import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/services/settlement.dart';

void main() {
  late RoomRepository repo;

  setUp(() => repo = RoomRepository());

  group('createRoom', () {
    test('creates a room with valid config', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      expect(code, matches(RegExp(r'^\d{4}$')));
      final room = repo.snapshot(code);
      expect(room?.status, RoomStatus.open);
      expect(room?.config.startingAmount, 1000);
    });

    test('rejects invalid startingAmount', () async {
      expect(
        () => repo.createRoom(
          startingAmount: 0,
          chipsPerUnit: 50,
          currencySymbol: CurrencySymbol.dollar,
        ),
        throwsArgumentError,
      );
    });
  });

  group('joinRoom', () {
    test('adds a player', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      await repo.joinRoom(code: code, name: 'Alice');
      expect(repo.snapshot(code)?.players.map((p) => p.name), ['Alice']);
    });

    test('rejects duplicate name case-insensitively', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      await repo.joinRoom(code: code, name: 'Alice');
      expect(() => repo.joinRoom(code: code, name: 'ALICE'),
          throwsA(isA<RoomError>().having((e) => e.code, 'code', RoomErrorCode.nameTaken)));
    });

    test('rejects unknown room', () async {
      expect(() => repo.joinRoom(code: '9999', name: 'Alice'),
          throwsA(isA<RoomError>().having((e) => e.code, 'code', RoomErrorCode.roomNotFound)));
    });

    test('rejects too-long name', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      expect(() => repo.joinRoom(code: code, name: 'a' * 50),
          throwsA(isA<RoomError>().having((e) => e.code, 'code', RoomErrorCode.nameInvalid)));
    });
  });

  group('submitPlayer / removePlayer', () {
    test('records submission', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      await repo.joinRoom(code: code, name: 'Alice');
      await repo.submitPlayer(
        code: code,
        name: 'Alice',
        buyInCount: 2,
        remainingChips: 1500,
      );
      final sub = repo.snapshot(code)!.players.first.submission!;
      expect(sub.buyInCount, 2);
      expect(sub.remainingChips, 1500);
    });

    test('submitPlayer accepts 0 buy-ins (gifted chips)', () async {
      final repo2 = RoomRepository(rng: Random(1));
      final code = await repo2.createRoom(
        startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar);
      await repo2.joinRoom(code: code, name: 'Gift');
      await repo2.submitPlayer(
        code: code, name: 'Gift', buyInCount: 0, remainingChips: 800);
      final sub = repo2.snapshot(code)!.players.single.submission!;
      expect(sub.buyInCount, 0);
      expect(sub.remainingChips, 800);
    });

    test('submitPlayer still rejects negative buy-ins', () async {
      final repo2 = RoomRepository(rng: Random(1));
      final code = await repo2.createRoom(
        startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar);
      await repo2.joinRoom(code: code, name: 'Neg');
      expect(
        () => repo2.submitPlayer(
            code: code, name: 'Neg', buyInCount: -1, remainingChips: 0),
        throwsA(isA<RoomError>()),
      );
    });

    test('removePlayer drops the row', () async {
      final repo2 = RoomRepository(rng: Random(1));
      final code = await repo2.createRoom(
        startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar);
      await repo2.joinRoom(code: code, name: 'Alice');
      await repo2.joinRoom(code: code, name: 'Bob');
      await repo2.removePlayer(code: code, name: 'Alice');
      expect(repo2.snapshot(code)!.players.map((p) => p.name), <String>['Bob']);
    });

    test('removePlayer is a no-op for an unknown name', () async {
      final repo2 = RoomRepository(rng: Random(1));
      final code = await repo2.createRoom(
        startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar);
      await repo2.joinRoom(code: code, name: 'Alice');
      await repo2.removePlayer(code: code, name: 'Nobody');
      expect(repo2.snapshot(code)!.players.single.name, 'Alice');
    });
  });

  group('settleRoom', () {
    test('happy path produces transfers and flips status', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      await repo.joinRoom(code: code, name: 'A');
      await repo.joinRoom(code: code, name: 'B');
      await repo.submitPlayer(code: code, name: 'A', buyInCount: 1, remainingChips: 1500);
      await repo.submitPlayer(code: code, name: 'B', buyInCount: 1, remainingChips: 500);
      await repo.settleRoom(code: code);
      final r = repo.snapshot(code)!;
      expect(r.status, RoomStatus.settled);
      expect(r.settlement!.transfers, hasLength(1));
    });

    test('throws when chips do not balance', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      await repo.joinRoom(code: code, name: 'A');
      await repo.joinRoom(code: code, name: 'B');
      await repo.submitPlayer(code: code, name: 'A', buyInCount: 1, remainingChips: 1500);
      await repo.submitPlayer(code: code, name: 'B', buyInCount: 1, remainingChips: 400);
      expect(() => repo.settleRoom(code: code),
          throwsA(isA<RoomError>().having((e) => e.code, 'code', RoomErrorCode.conservationFailed)));
      expect(repo.snapshot(code)!.status, RoomStatus.open);
    });
  });

  group('removeRoom', () {
    test('removes a known room', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      expect(repo.snapshot(code), isNotNull);
      await repo.removeRoom(code);
      expect(repo.snapshot(code), isNull);
    });

    test('is a no-op for unknown code', () async {
      await repo.removeRoom('9999'); // must not throw
      expect(repo.snapshot('9999'), isNull);
    });

    test('removes a room even when it has players', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      await repo.joinRoom(code: code, name: 'Alice');
      await repo.removeRoom(code);
      expect(repo.snapshot(code), isNull);
    });
  });

  group('renamePlayer', () {
    late String code;

    setUp(() async {
      code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      await repo.joinRoom(code: code, name: 'Alice', fromBrowser: true);
      await repo.joinRoom(code: code, name: 'Bob', fromBrowser: true);
    });

    List<Player> players() => repo.snapshot(code)!.players;
    Matcher roomError(RoomErrorCode c) =>
        throwsA(isA<RoomError>().having((e) => e.code, 'code', c));

    test('keeps order, joinedAt and submission; records the old name', () async {
      await repo.submitPlayer(
          code: code, name: 'Alice', buyInCount: 2, remainingChips: 1800);
      final before = players().first;

      await repo.renamePlayer(code: code, name: 'alice', newName: '  Alicia ');

      expect(players().map((p) => p.name), ['Alicia', 'Bob']);
      expect(players().first.joinedAt, before.joinedAt);
      expect(players().first.submission, same(before.submission));
      expect(players().first.formerNames, ['Alice']);
      expect(players().first.joinedFromBrowser, isTrue);
    });

    test('rejects another player\'s name and leaves state unchanged', () async {
      await expectLater(
          repo.renamePlayer(code: code, name: 'Alice', newName: 'BOB'),
          roomError(RoomErrorCode.nameTaken));
      expect(players().map((p) => p.name), ['Alice', 'Bob']);
      expect(players().first.formerNames, isEmpty);
    });

    test('case-only rename adds no former name', () async {
      await repo.renamePlayer(code: code, name: 'Alice', newName: 'ALICE');
      expect(players().first.name, 'ALICE');
      expect(players().first.formerNames, isEmpty);
    });

    test('rejects an empty or too long name', () async {
      for (final bad in ['   ', 'a' * 25]) {
        await expectLater(
            repo.renamePlayer(code: code, name: 'Alice', newName: bad),
            roomError(RoomErrorCode.nameInvalid));
      }
      expect(players().first.name, 'Alice');
    });

    test('rejects an unknown room or player', () async {
      await expectLater(
          repo.renamePlayer(code: 'nope', name: 'Alice', newName: 'X'),
          roomError(RoomErrorCode.roomNotFound));
      await expectLater(
          repo.renamePlayer(code: code, name: 'Nobody', newName: 'X'),
          roomError(RoomErrorCode.playerNotInRoom));
    });

    test('rejects a settled room', () async {
      await repo.submitPlayer(
          code: code, name: 'Alice', buyInCount: 1, remainingChips: 1500);
      await repo.submitPlayer(
          code: code, name: 'Bob', buyInCount: 1, remainingChips: 500);
      await repo.settleRoom(code: code);
      await expectLater(
          repo.renamePlayer(code: code, name: 'Alice', newName: 'Alicia'),
          roomError(RoomErrorCode.roomClosed));
      expect(players().first.name, 'Alice');
    });

    test('submit with the old name updates the renamed player', () async {
      await repo.renamePlayer(code: code, name: 'Alice', newName: 'Alicia');
      await repo.submitPlayer(
          code: code, name: 'ALICE', buyInCount: 3, remainingChips: 900);
      expect(players(), hasLength(2));
      expect(players().first.submission!.buyInCount, 3);
    });

    test('a former name is reserved against a new join', () async {
      await repo.renamePlayer(code: code, name: 'Alice', newName: 'Alicia');
      for (final fromBrowser in [true, false]) {
        await expectLater(
            repo.joinRoom(code: code, name: 'ALICE', fromBrowser: fromBrowser),
            roomError(RoomErrorCode.nameTaken));
      }
      expect(players().map((p) => p.name), ['Alicia', 'Bob']);
      expect(players().first.formerNames, ['Alice']);
    });

    test('another player cannot be renamed onto a former name', () async {
      await repo.renamePlayer(code: code, name: 'Alice', newName: 'Alicia');
      await expectLater(
          repo.renamePlayer(code: code, name: 'Bob', newName: 'alice'),
          roomError(RoomErrorCode.nameTaken));
      expect(players().map((p) => p.name), ['Alicia', 'Bob']);
      expect(players().first.formerNames, ['Alice']);
      expect(players().last.formerNames, isEmpty);

      // So Alice's phone still writes to her own row.
      await repo.submitPlayer(
          code: code, name: 'Alice', buyInCount: 1, remainingChips: 700);
      expect(players().first.submission!.remainingChips, 700);
      expect(players().last.submission, isNull);
    });

    test('hand-typed players keep no former name and can swap', () async {
      await repo.joinRoom(code: code, name: 'Carl');
      await repo.joinRoom(code: code, name: 'Dee');
      await repo.renamePlayer(code: code, name: 'Carl', newName: 'Temp');
      await repo.renamePlayer(code: code, name: 'Dee', newName: 'Carl');
      await repo.renamePlayer(code: code, name: 'Temp', newName: 'Dee');
      expect(players().map((p) => p.name), ['Alice', 'Bob', 'Dee', 'Carl']);
      expect(players()[2].formerNames, isEmpty);
      expect(players()[3].formerNames, isEmpty);
      expect(players()[2].joinedFromBrowser, isFalse);
    });

    test('renaming back drops the name from its own former names', () async {
      await repo.renamePlayer(code: code, name: 'Alice', newName: 'Alicia');
      await repo.renamePlayer(code: code, name: 'Alicia', newName: 'Alice');
      expect(players().first.formerNames, ['Alicia']);
    });
  });

  group('ids and stored nets', () {
    Future<String> make() => repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar);

    test('createRoom ids are unique, revision starts at 0', () async {
      final a = repo.snapshot(await make())!;
      final b = repo.snapshot(await make())!;
      expect(a.id, isNot(b.id));
      expect(a.id, matches(RegExp(r'^[0-9a-f-]{36}$')));
      expect(a.revision, 0);
    });

    test('settleRoom stores netsCents equal to the result nets', () async {
      final code = await make();
      await repo.joinRoom(code: code, name: 'A');
      await repo.joinRoom(code: code, name: 'B');
      await repo.submitPlayer(
          code: code, name: 'A', buyInCount: 1, remainingChips: 1500);
      await repo.submitPlayer(
          code: code, name: 'B', buyInCount: 1, remainingChips: 497);
      final result =
          await repo.settleRoom(code: code, override: true) as SettlementOk;
      expect(repo.snapshot(code)!.settlement!.netsCents, result.netsCents);
      expect(result.netsCents, {'A': 1003, 'B': -1003});
    });
  });
}
