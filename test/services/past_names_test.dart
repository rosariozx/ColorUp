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
}
