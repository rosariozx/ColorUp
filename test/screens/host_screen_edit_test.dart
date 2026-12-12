import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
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
  @override
  Future<Room?> loadActiveRoom() async => null;
  @override
  Future<List<Room>> loadSettledRooms() async => <Room>[];
  @override
  Future<void> saveRoom(Room room) async => saved.add(room);
  @override
  Future<void> markSettled(Room room) async {}
  @override
  Future<void> deleteRoom(String code) async => deleted.add(code);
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

Future<_Harness> _pump(WidgetTester tester) async {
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
  final h = _Harness(repo, store, code);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      roomRepositoryProvider.overrideWithValue(repo),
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
}
