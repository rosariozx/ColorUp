import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/past_names.dart';

Room _game(List<String> names) => Room(
      code: '1234',
      createdAt: DateTime.utc(2026, 1, 1),
      status: RoomStatus.settled,
      config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: [
        for (final String n in names)
          Player(name: n, joinedAt: DateTime.utc(2026, 1, 1)),
      ],
    );

void main() {
  test('most frequent first, ties by most recent game', () {
    // Newest first, like RoomStore.loadSettledRooms.
    final games = [
      _game(['Zed', 'Amy']),
      _game(['Bob', 'Amy']),
      _game(['Cat']),
    ];
    expect(pastPlayerNames(games, exclude: const <String>[]),
        ['Amy', 'Zed', 'Bob', 'Cat']);
  });

  test('counts case-insensitively and shows the newest spelling', () {
    final games = [
      _game(['Max']),
      _game(['amy']),
      _game(['AMY']),
    ];
    expect(pastPlayerNames(games, exclude: const <String>[]), ['amy', 'Max']);
  });

  test('excludes present players, ignoring case', () {
    final games = [
      _game(['Amy', 'Bob'])
    ];
    expect(pastPlayerNames(games, exclude: ['AMY']), ['Bob']);
  });

  test('keeps at most the limit, 8 by default', () {
    final games = [
      _game([for (int i = 0; i < 12; i++) 'P$i'])
    ];
    expect(pastPlayerNames(games, exclude: const <String>[]), hasLength(8));
    expect(pastPlayerNames(games, exclude: const <String>[], limit: 2),
        ['P0', 'P1']);
  });

  test('no games, no names', () {
    expect(pastPlayerNames(const <Room>[], exclude: const <String>[]), isEmpty);
  });

  group('with the group\'s names', () {
    test('phone names first, then group names fill in', () {
      final games = [
        _game(['Zed', 'Amy']),
      ];
      expect(
          pastPlayerNames(games,
              exclude: const <String>[],
              groupNames: const ['Ian', 'Amy', 'Kk']),
          ['Zed', 'Amy', 'Ian', 'Kk']);
    });

    test('a phone name takes the group spelling', () {
      final games = [
        _game(['amy', 'zeyu  li']),
      ];
      expect(
          pastPlayerNames(games,
              exclude: const <String>[], groupNames: const ['Amy', 'Zeyu Li']),
          ['Amy', 'Zeyu Li']);
    });

    test('excluded names (already in the room) are skipped from both', () {
      expect(
          pastPlayerNames([
            _game(['Amy'])
          ], exclude: const <String>[
            'AMY',
            'ian'
          ], groupNames: const [
            'Ian',
            'Amy',
            'Kk'
          ]),
          ['Kk']);
    });

    test('group names fill up to groupLimit in total; phone names keep limit',
        () {
      final List<String> phone = [for (int i = 0; i < 10; i++) 'P$i'];
      final List<String> group = [for (int i = 0; i < 10; i++) 'G$i'];
      final List<String> out = pastPlayerNames([_game(phone)],
          exclude: const <String>[], groupNames: group);
      expect(out.length, 12);
      expect(out.take(8), [for (int i = 0; i < 8; i++) 'P$i']);
      expect(out.skip(8), ['G0', 'G1', 'G2', 'G3']);
    });

    test('a fresh phone gets the group\'s names', () {
      expect(
          pastPlayerNames(const [],
              exclude: const <String>[], groupNames: const ['Ian', 'Kk']),
          ['Ian', 'Kk']);
    });
  });
}
