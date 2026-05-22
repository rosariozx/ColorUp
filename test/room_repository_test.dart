import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/room_repository.dart';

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

  group('submitPlayer / markAbsent', () {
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

    test('markAbsent zeroes a player', () async {
      final code = await repo.createRoom(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      );
      await repo.joinRoom(code: code, name: 'Bob');
      await repo.markAbsent(code: code, name: 'Bob');
      final sub = repo.snapshot(code)!.players.first.submission!;
      expect(sub.markedAbsent, true);
      expect(sub.buyInCount, 0);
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
}
