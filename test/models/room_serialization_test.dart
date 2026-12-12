import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/game_id.dart';

void main() {
  group('Room JSON round-trip', () {
    test('settled room with submissions + settlement', () {
      final epoch = DateTime.utc(2026, 5, 30, 14, 32);
      final later = DateTime.utc(2026, 5, 30, 16, 45);
      final room = Room(
        code: '1234',
        createdAt: epoch,
        status: RoomStatus.settled,
        settledAt: later,
        config: const RoomConfig(
          startingAmount: 1000,
          chipsPerUnit: 50,
          currencySymbol: CurrencySymbol.dollar,
        ),
        players: <Player>[
          Player(
            name: 'Alice',
            joinedAt: epoch,
            submission: PlayerSubmission(
              buyInCount: 1,
              remainingChips: 1500,
              submittedAt: later,
            ),
          ),
        ],
      );
      room.settlement = const Settlement(
        transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)],
      );

      final encoded = room.toJson();
      final decoded = Room.fromJson(encoded);

      expect(decoded.code, '1234');
      expect(decoded.status, RoomStatus.settled);
      expect(decoded.settledAt, later);
      expect(decoded.config.startingAmount, 1000);
      expect(decoded.config.chipsPerUnit, 50);
      expect(decoded.config.currencySymbol, CurrencySymbol.dollar);
      expect(decoded.players.single.name, 'Alice');
      expect(decoded.players.single.submission!.remainingChips, 1500);
      expect(decoded.settlement!.transfers.single.amount, 10.0);
    });

    test('open room with no submissions or settlement', () {
      final t = DateTime.utc(2026, 5, 30, 14, 32);
      final room = Room(
        code: '0192',
        createdAt: t,
        status: RoomStatus.open,
        config: const RoomConfig(
          startingAmount: 500,
          chipsPerUnit: 25,
          currencySymbol: CurrencySymbol.yuan,
          hostLocale: 'zh',
        ),
        players: <Player>[Player(name: 'Solo', joinedAt: t)],
      );

      final decoded = Room.fromJson(room.toJson());

      expect(decoded.status, RoomStatus.open);
      expect(decoded.settledAt, isNull);
      expect(decoded.settlement, isNull);
      expect(decoded.config.hostLocale, 'zh');
      expect(decoded.players.single.submission, isNull);
    });

    test('absent player round-trips', () {
      final t = DateTime.utc(2026, 5, 30, 14, 32);
      final room = Room(
        code: '5555',
        createdAt: t,
        status: RoomStatus.open,
        config: const RoomConfig(
          startingAmount: 1000,
          chipsPerUnit: 50,
          currencySymbol: CurrencySymbol.dollar,
        ),
        players: <Player>[
          Player(
            name: 'Ghost',
            joinedAt: t,
            submission: PlayerSubmission(
              buyInCount: 0,
              remainingChips: 0,
              submittedAt: t,
              markedAbsent: true,
            ),
          ),
        ],
      );

      final decoded = Room.fromJson(room.toJson());
      expect(decoded.players.single.submission!.markedAbsent, isTrue);
    });

    test('formerNames round-trips, and is omitted or empty when absent', () {
      final t = DateTime.utc(2026, 5, 30, 14, 32);
      final renamed =
          Player(name: 'Alicia', joinedAt: t, formerNames: ['Alice']);
      final decoded = Player.fromJson(
          jsonDecode(jsonEncode(renamed.toJson())) as Map<String, Object?>);
      expect(decoded.formerNames, ['Alice']);

      final json = Player(name: 'Solo', joinedAt: t).toJson();
      expect(json.containsKey('joinedFromBrowser'), isFalse);
      expect(Player.fromJson(json).joinedFromBrowser, isFalse);

      final browser =
          Player(name: 'Web', joinedAt: t, joinedFromBrowser: true);
      expect(
          Player.fromJson(jsonDecode(jsonEncode(browser.toJson()))
                  as Map<String, Object?>)
              .joinedFromBrowser,
          isTrue);
      expect(json.containsKey('formerNames'), isFalse);
      final loaded = Player.fromJson(json);
      expect(loaded.formerNames, isEmpty);
      loaded.formerNames.add('x'); // growable
    });
  });

  group('Room id, revision, netsCents', () {
    Room settled({String? id, int revision = 0, Map<String, int>? nets}) {
      final t = DateTime.utc(2026, 5, 30, 14, 32);
      return Room(
        id: id,
        revision: revision,
        code: '1234',
        createdAt: t,
        status: RoomStatus.settled,
        settledAt: t,
        config: const RoomConfig(
            startingAmount: 1000,
            chipsPerUnit: 50,
            currencySymbol: CurrencySymbol.dollar),
        players: <Player>[
          Player(
              name: 'Alice',
              joinedAt: t,
              submission: PlayerSubmission(
                  buyInCount: 1, remainingChips: 1500, submittedAt: t)),
          Player(
              name: 'Bob',
              joinedAt: t,
              submission: PlayerSubmission(
                  buyInCount: 1, remainingChips: 500, submittedAt: t)),
        ],
      )..settlement = Settlement(
          transfers: const <Transfer>[
            Transfer(from: 'Bob', to: 'Alice', amount: 10.0)
          ],
          netsCents: nets ?? const <String, int>{},
        );
    }

    test('round-trips id, revision and netsCents', () {
      final room = settled(
          id: 'abc', revision: 3, nets: {'Alice': 1000, 'Bob': -1000});
      final back =
          Room.fromJson(jsonDecode(jsonEncode(room.toJson())) as Map<String, Object?>);
      expect(back.id, 'abc');
      expect(back.revision, 3);
      expect(back.settlement!.netsCents, {'Alice': 1000, 'Bob': -1000});
    });

    test('missing id falls back to legacyGameId', () {
      final json = settled(nets: {'Alice': 1000, 'Bob': -1000}).toJson()
        ..remove('id')
        ..remove('revision');
      final back = Room.fromJson(json);
      expect(back.id, legacyGameId('1234', DateTime.utc(2026, 5, 30, 14, 32)));
      expect(back.revision, 0);
    });

    test('legacy settled room gains netsCents summing to 0', () {
      final json = settled().toJson();
      (json['settlement'] as Map<String, Object?>).remove('netsCents');
      final back = Room.fromJson(json);
      expect(back.settlement!.netsCents, {'Alice': 1000, 'Bob': -1000});
      expect(back.settlement!.netsCents.values.fold<int>(0, (a, b) => a + b), 0);
    });

    test('legacy room that cannot recompute keeps empty nets', () {
      final json = settled().toJson();
      (json['settlement'] as Map<String, Object?>).remove('netsCents');
      final players = json['players'] as List<dynamic>;
      (players[1] as Map<String, Object?>)['submission'] = null;
      expect(Room.fromJson(json).settlement!.netsCents, isEmpty);
    });
  });
}
