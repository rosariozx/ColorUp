import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/history_screen.dart';
import 'package:colorup/services/room_store.dart';
import 'package:colorup/theme/app_theme.dart';

class FakeStore implements RoomStore {
  final List<Room> rooms;
  final List<String> deleted = <String>[];
  FakeStore(this.rooms);

  @override
  Future<Room?> loadActiveRoom() async => null;

  @override
  Future<List<Room>> loadSettledRooms() async => List<Room>.from(rooms);

  @override
  Future<void> saveRoom(Room room) async {}

  @override
  Future<void> markSettled(Room room) async {}

  @override
  Future<void> deleteRoom(String id) async {
    deleted.add(id);
    rooms.removeWhere((r) => r.id == id);
  }

  @override
  Future<void> migrateLegacy() async {}

  @override
  Future<Set<String>> openRoomCodes() async => <String>{};
}

Room makeSettled(String code, int day, {String? id}) {
  final t = DateTime.utc(2026, 5, day);
  final r = Room(
    id: id,
    code: code,
    createdAt: t,
    status: RoomStatus.settled,
    settledAt: t,
    config: const RoomConfig(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    ),
    players: <Player>[
      Player(
        name: 'Alice',
        joinedAt: t,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 1500, submittedAt: t),
      ),
      Player(
        name: 'Bob',
        joinedAt: t,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 500, submittedAt: t),
      ),
    ],
  );
  r.settlement = const Settlement(
      transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)]);
  return r;
}

void main() {
  Future<void> pump(WidgetTester tester, FakeStore store) async {
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(await _prefs()),
        roomStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HistoryScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('empty state shown when no rooms', (tester) async {
    await pump(tester, FakeStore(<Room>[]));
    expect(find.text('No past sessions yet'), findsOneWidget);
  });

  testWidgets('renders rows for each room', (tester) async {
    final store = FakeStore(<Room>[
      makeSettled('1111', 17),
      makeSettled('2222', 30),
    ]);
    await pump(tester, store);
    expect(find.textContaining('#1111'), findsOneWidget);
    expect(find.textContaining('#2222'), findsOneWidget);
  });

  testWidgets('swipe-to-delete shows undo snackbar', (tester) async {
    final store = FakeStore(<Room>[makeSettled('1234', 30)]);
    await pump(tester, store);
    await tester.drag(find.textContaining('#1234'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Deleted'), findsOneWidget);
    expect(find.text('UNDO'), findsOneWidget);
  });

  testWidgets('deleting and undoing targets the right game when codes match',
      (tester) async {
    final a = makeSettled('1234', 10, id: 'game-a');
    final b = makeSettled('1234', 20, id: 'game-b');
    final store = FakeStore(<Room>[a, b]);
    await pump(tester, store);
    final rows = find.textContaining('#1234');
    expect(rows, findsNWidgets(2));
    await tester.drag(rows.first, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(store.deleted.single, anyOf('game-a', 'game-b'));
    final deletedId = store.deleted.single;
    expect(rows, findsOneWidget);
    await tester.tap(find.text('UNDO'));
    await tester.pumpAndSettle();
    expect(rows, findsNWidgets(2));
    expect(store.deleted, <String>[deletedId]);
  });
}

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return SharedPreferences.getInstance();
}
