import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/screens/host_screen.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/edit_draft.dart';
import 'package:colorup/services/embedded_server.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/services/room_store.dart';
import 'package:colorup/theme/app_theme.dart';

import 'edit_helpers.dart';

/// Fails the test if edit mode ever touches the embedded server.
class _ForbiddenServer extends ColorUpServer {
  _ForbiddenServer(super.repo);
  bool started = false;
  @override
  Future<void> start({address, int port = 0}) async => started = true;
}

class _RecordingStore implements RoomStore {
  final List<Room> saved = <Room>[];
  final List<String> deleted = <String>[];
  final List<Room> settled = <Room>[];
  @override
  Future<Room?> loadActiveRoom() async => null;
  @override
  Future<List<Room>> loadSettledRooms() async => settled;
  @override
  Future<void> saveRoom(Room room) async => saved.add(room);
  @override
  Future<void> markSettled(Room room) async {}
  @override
  Future<void> deleteRoom(String id) async => deleted.add(id);

  @override
  Future<void> migrateLegacy() async {}

  @override
  Future<Set<String>> openRoomCodes() async => <String>{};
}

class _Harness {
  final RoomRepository repo;
  final _RecordingStore store;
  final String code;
  final _ForbiddenServer server;
  Room? popped;
  bool returned = false;
  _Harness(this.repo, this.store, this.code)
      : server = _ForbiddenServer(repo);
  Room get saved => repo.snapshot(code)!;
}

Future<_Harness> _pump(WidgetTester tester,
    {List<String> pastNames = const <String>[]}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final store = _RecordingStore();
  final repo = RoomRepository(store: store);
  final code = await repo.createRoom(
    startingAmount: 1000,
    chipsPerUnit: 50,
    currencySymbol: CurrencySymbol.dollar,
  );
  await repo.joinRoom(code: code, name: 'Alice');
  await repo.submitPlayer(
      code: code, name: 'Alice', buyInCount: 1, remainingChips: 1500);
  await repo.joinRoom(code: code, name: 'Bob');
  await repo.submitPlayer(
      code: code, name: 'Bob', buyInCount: 1, remainingChips: 500);
  await repo.settleRoom(code: code);
  store.saved.clear();
  if (pastNames.isNotEmpty) {
    store.settled.add(Room(
      code: '9999',
      createdAt: DateTime.utc(2026, 1, 1),
      status: RoomStatus.settled,
      config: repo.snapshot(code)!.config,
      players: [
        for (final String n in pastNames)
          Player(name: n, joinedAt: DateTime.utc(2026, 1, 1)),
      ],
    ));
  }
  final h = _Harness(repo, store, code);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      roomRepositoryProvider.overrideWithValue(repo),
      roomStoreProvider.overrideWithValue(store),
      embeddedServerProvider.overrideWithValue(h.server),
      currencyPreferenceProvider.overrideWith(
          () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
      deviceCountryProvider.overrideWithValue('US'),
      roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                h.popped = await Navigator.of(context).push<Room>(
                  MaterialPageRoute<Room>(
                    builder: (_) =>
                        HostScreen(draft: EditDraft.from(repo.snapshot(code)!)),
                  ),
                );
                h.returned = true;
              },
              child: const Text('open editor'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open editor'));
  await tester.pumpAndSettle();
  return h;
}

void main() {
  testWidgets('edit mode chrome: title, Recalculate, no join panel or server',
      (tester) async {
    final h = await _pump(tester);
    expect(find.text('Edit results'), findsOneWidget);
    expect(find.text('Recalculate'), findsOneWidget);
    expect(find.text('Settle'), findsNothing);
    expect(find.text('Refresh'), findsNothing);
    expect(h.server.started, isFalse);
  });

  testWidgets('editing chips and recalculating replaces the saved result',
      (tester) async {
    final h = await _pump(tester);
    final createdAt = h.saved.createdAt;
    final settledAt = h.saved.settledAt;

    await editChips(tester, 'Alice', 1800);
    await editChips(tester, 'Bob', 200);
    // Nothing is committed while editing.
    expect(h.saved.players[0].submission!.remainingChips, 1500);

    await tester.tap(find.text('Recalculate'));
    await tester.pumpAndSettle();

    expect(h.returned, isTrue);
    expect(h.popped, isNotNull);
    expect(h.saved.players[0].submission!.remainingChips, 1800);
    expect(h.saved.settlement!.transfers.single.amount, 16.0);
    expect(h.saved.status, RoomStatus.settled);
    expect(h.saved.createdAt.isAtSameMomentAs(createdAt), isTrue);
    expect(h.saved.settledAt!.isAtSameMomentAs(settledAt!), isTrue);
    expect(h.store.saved.single.code, h.code);
    expect(h.store.deleted, isEmpty);
  });

  testWidgets('back without changes pops null and leaves the game alone',
      (tester) async {
    final h = await _pump(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsNothing);
    expect(h.returned, isTrue);
    expect(h.popped, isNull);
    expect(h.repo.snapshot(h.code), isNotNull);
    expect(h.saved.players[0].submission!.remainingChips, 1500);
    expect(h.store.deleted, isEmpty);
    expect(h.store.saved, isEmpty);
  });

  testWidgets('back after edits confirms, then discards without saving',
      (tester) async {
    final h = await _pump(tester);
    await editChips(tester, 'Alice', 1800);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(h.returned, isTrue);
    expect(h.popped, isNull);
    expect(h.saved.players[0].submission!.remainingChips, 1500);
    expect(h.store.deleted, isEmpty);
    expect(h.store.saved, isEmpty);
  });

  testWidgets('system back with changes shows the discard dialog',
      (tester) async {
    final h = await _pump(tester);
    await editChips(tester, 'Alice', 1800);

    final NavigatorState nav = tester.state(find.byType(Navigator));
    await nav.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(h.returned, isFalse);
    expect(find.text('Edit results'), findsOneWidget);
  });

  testWidgets('swiping a row away in edit mode removes them from the draft only',
      (tester) async {
    final h = await _pump(tester);
    await tester.drag(find.text('Bob'), const Offset(-700, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rowRemove')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Bob'), findsNothing);
    expect(find.text('Alice'), findsOneWidget);
    expect(h.saved.players, hasLength(2));
    expect(h.store.saved, isEmpty);
  });

  testWidgets('a failed commit shows a snackbar and Recalculate can retry',
      (tester) async {
    final h = await _pump(tester);
    final Room saved = h.saved;
    await editChips(tester, 'Alice', 1800);
    await editChips(tester, 'Bob', 200);

    // Another game grabs the code while editing.
    final intruder = Room(
      code: h.code,
      createdAt: DateTime.now().add(const Duration(days: 1)),
      status: RoomStatus.open,
      config: saved.config,
      players: [],
    );
    h.repo.hydrate(intruder);

    await tester.tap(find.text('Recalculate'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(h.returned, isFalse);
    expect(find.text('Edit results'), findsOneWidget);
    expect(h.store.saved, isEmpty);

    // Conflict cleared: the same draft settles again (it was reopened).
    h.repo.hydrate(saved);
    await tester.tap(find.text('Recalculate'));
    await tester.pumpAndSettle();
    expect(h.returned, isTrue);
    expect(h.popped!.players[0].submission!.remainingChips, 1800);
    expect(h.saved.settlement!.transfers.single.amount, 16.0);
  });

  testWidgets('renaming then recalculating saves the new name', (tester) async {
    final h = await _pump(tester);
    await renameInSheet(tester, 'Alice', 'Alicia');
    expect(find.text('Alicia'), findsOneWidget);
    expect(h.saved.players[0].name, 'Alice');

    await tester.tap(find.text('Recalculate'));
    await tester.pumpAndSettle();

    expect(h.returned, isTrue);
    expect(h.saved.players[0].name, 'Alicia');
    expect(h.saved.players[0].submission!.remainingChips, 1500);
    expect(h.store.saved.single.players[0].name, 'Alicia');
  });

  testWidgets('back after only a rename asks to discard', (tester) async {
    final h = await _pump(tester);
    await renameInSheet(tester, 'Alice', 'Alicia');

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(h.saved.players[0].name, 'Alice');
    expect(h.store.saved, isEmpty);
  });

  testWidgets('renaming the host in edit mode keeps the saved host name',
      (tester) async {
    await _pump(tester);
    final prefs = await SharedPreferences.getInstance();
    await RoomDefaults(prefs).saveHostName('Alice');
    await renameInSheet(tester, 'Alice', 'Alicia');
    expect(RoomDefaults(prefs).hostName, 'Alice');
  });

  testWidgets('edit mode suggests past names not already in the draft',
      (tester) async {
    await _pump(tester, pastNames: ['Alice', 'Bob', 'Carol']);
    final Finder add = find.byKey(const Key('addPlayerButton'));
    await tester.scrollUntilVisible(add, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(add);
    await tester.pumpAndSettle();

    expect(find.byType(ActionChip), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Carol'), findsOneWidget);
  });
}
