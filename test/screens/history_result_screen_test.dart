import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/history_result_screen.dart';
import 'package:colorup/services/room_store.dart';
import 'package:colorup/theme/app_theme.dart';

class OneRoomStore implements RoomStore {
  final Room room;
  OneRoomStore(this.room);
  @override
  Future<Room?> loadActiveRoom() async => null;
  @override
  Future<List<Room>> loadSettledRooms() async => <Room>[room];
  @override
  Future<void> saveRoom(Room room) async {}
  @override
  Future<void> markSettled(Room room) async {}
  @override
  Future<void> deleteRoom(String code) async {}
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
        roomStoreProvider.overrideWithValue(OneRoomStore(room)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HistoryResultScreen(code: '1234'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Share image'), findsOneWidget);
    expect(find.text('Copy as text'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
    expect(find.text('Alice'), findsWidgets);
    expect(find.text('Bob'), findsWidgets);
  });
}
