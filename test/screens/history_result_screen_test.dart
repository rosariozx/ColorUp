import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/history_result_screen.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/services/room_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/theme/app_theme.dart';

import 'edit_helpers.dart';

class OneRoomStore implements RoomStore {
  Room room;
  OneRoomStore(this.room);
  @override
  Future<Room?> loadActiveRoom() async => null;
  @override
  Future<List<Room>> loadSettledRooms() async => <Room>[room];
  @override
  Future<void> saveRoom(Room room) async => this.room = room;
  @override
  Future<void> markSettled(Room room) async {}
  @override
  Future<void> deleteRoom(String id) async {}

  @override
  Future<void> migrateLegacy() async {}

  @override
  Future<Set<String>> openRoomCodes() async => <String>{};
}

Room makeSettled(String code) {
  final t = DateTime.utc(2026, 5, 30);
  final r = Room(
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
              buyInCount: 1, remainingChips: 1500, submittedAt: t)),
      Player(
          name: 'Bob',
          joinedAt: t,
          submission: PlayerSubmission(
              buyInCount: 1, remainingChips: 500, submittedAt: t)),
    ],
  );
  r.settlement = const Settlement(
      transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)]);
  return r;
}

void main() {
  testWidgets('renders body + Share image / Copy buttons, no Done',
      (tester) async {
    final room = makeSettled('1234');
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(await _prefs()),
        roomStoreProvider.overrideWithValue(OneRoomStore(room)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HistoryResultScreen(id: room.id),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Share image'), findsOneWidget);
    expect(find.text('Copy as text'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
    expect(find.text('Alice'), findsWidgets);
    expect(find.text('Bob'), findsWidgets);
  });

  testWidgets('Edit results -> Recalculate shows and saves the new result',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = OneRoomStore(makeSettled('1234'));
    // History game is only on disk: the repository has nothing in memory.
    final repo = RoomRepository(store: store);
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(await _prefs()),
        roomStoreProvider.overrideWithValue(store),
        roomRepositoryProvider.overrideWithValue(repo),
        roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HistoryResultScreen(id: store.room.id),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit results'));
    await tester.pumpAndSettle();
    expect(find.text('Recalculate'), findsOneWidget);

    await editChips(tester, 'Alice', 1800);
    await editChips(tester, 'Bob', 200);
    await tester.tap(find.text('Recalculate'));
    await tester.pumpAndSettle();

    expect(find.text('Recalculate'), findsNothing);
    expect(find.text('Share image'), findsOneWidget);
    expect(store.room.players[0].submission!.remainingChips, 1800);
    expect(store.room.settlement!.transfers.single.amount, 16.0);
    expect(store.room.settledAt, DateTime.utc(2026, 5, 30));
    // The screen shows the recalculated transfer ($16 instead of $10).
    expect(find.textContaining('16', skipOffstage: false), findsWidgets);
  });
}

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return SharedPreferences.getInstance();
}
