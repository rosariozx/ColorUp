import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/embedded_server.dart';
import 'package:colorup/services/group_link.dart';
import 'package:colorup/services/group_settings.dart';
import 'package:colorup/services/network_info.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/services/room_store.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/host_screen.dart';
import 'package:colorup/widgets/branded_loader.dart';
import 'package:colorup/widgets/buy_in_pill.dart';
import 'package:colorup/widgets/host_hero.dart';
import 'package:colorup/widgets/player_roster_row.dart';
import 'package:colorup/widgets/room_code_card.dart';
import 'package:colorup/widgets/stepper_field.dart';
import 'package:colorup/widgets/wifi_error_panel.dart';
import 'package:colorup/widgets/your_numbers_form.dart';

class _FakeNetworkInfoService extends NetworkInfoService {
  @override
  Future<String?> getLanIp() async => null;
}

/// Stands in for a device with no usable local network: binding always fails
/// and `port` therefore stays null. Also keeps tests from opening real sockets.
class _UnbindableServer extends ColorUpServer {
  _UnbindableServer(super.repo);
  @override
  Future<void> start({InternetAddress? address, int port = 0}) async {
    throw const SocketException('local network unavailable');
  }
}

class _FakeLanNetworkInfoService extends NetworkInfoService {
  @override
  Future<String?> getLanIp() async => '192.168.1.5';
}

/// Reports a bound port without opening a socket, so the join URL resolves.
class _BoundServer extends ColorUpServer {
  _BoundServer(super.repo);
  @override
  int? get port => 8080;
}

/// Stands in for the file-backed store: serves [settled] as past games.
class _FakeStore implements RoomStore {
  final List<Room> settled;
  final bool fails;
  _FakeStore({this.settled = const <Room>[], this.fails = false});
  @override
  Future<Room?> loadActiveRoom() async => null;
  @override
  Future<List<Room>> loadSettledRooms() async =>
      fails ? throw const FileSystemException('unreadable') : settled;
  @override
  Future<void> saveRoom(Room room) async {}
  @override
  Future<void> markSettled(Room room) async {}
  @override
  Future<void> deleteRoom(String id) async {}

  @override
  Future<void> migrateLegacy() async {}

  @override
  Future<Set<String>> openRoomCodes() async => <String>{};
}

Room _pastGame(List<String> names) => Room(
      code: '9999',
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

Future<(RoomRepository, String)> _newRoom(
    [List<String> players = const <String>[]]) async {
  SharedPreferences.setMockInitialValues({});
  final repo = RoomRepository();
  final code = await repo.createRoom(
    startingAmount: 1000,
    chipsPerUnit: 50,
    currencySymbol: CurrencySymbol.dollar,
  );
  for (final String name in players) {
    await repo.joinRoom(code: code, name: name);
    await repo.submitPlayer(
        code: code, name: name, buyInCount: 1, remainingChips: 1000);
  }
  return (repo, code);
}

/// The host screen with no usable network: everything is typed in by hand.
Future<void> _pumpOffline(WidgetTester tester, RoomRepository repo, String code,
    {RoomStore? store, List<Override> extra = const <Override>[]}) async {
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...extra,
      roomRepositoryProvider.overrideWithValue(repo),
      roomStoreProvider.overrideWithValue(store ?? _FakeStore()),
      hostSessionProvider
          .overrideWith((ref) => HostSessionNotifier()..setCode(code)),
      networkInfoProvider.overrideWithValue(_FakeNetworkInfoService()),
      embeddedServerProvider.overrideWithValue(_UnbindableServer(repo)),
      currencyPreferenceProvider.overrideWith(
          () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
      deviceCountryProvider.overrideWithValue('US'),
      roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HostScreen(),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _openAddSheet(WidgetTester tester) async {
  final Finder add = find.byKey(const Key('addPlayerButton'));
  await tester.scrollUntilVisible(add, 200,
      scrollable: find.byType(Scrollable).first);
  await tester.tap(add);
  await tester.pumpAndSettle();
}

Future<void> _tapInSheet(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _fillAndSubmit(WidgetTester tester,
    {String? name, String? chips}) async {
  if (name != null) {
    await tester.enterText(find.byKey(const Key('ynName')), name);
  }
  if (chips != null) {
    await tester.enterText(find.byKey(const Key('ynChips')), chips);
  }
  // Let the focused field scroll itself into view first.
  await tester.pumpAndSettle();
  await _tapInSheet(tester, find.byKey(const Key('ynSubmit')));
}

Future<void> _openEditSheet(WidgetTester tester, String name) async {
  await tester.scrollUntilVisible(find.text(name), 100,
      scrollable: find.byType(Scrollable).first);
  final Finder row = find.ancestor(
      of: find.text(name), matching: find.byType(PlayerRosterRow));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

/// Submits with the button at the very bottom of the sheet's viewport, where
/// an error below it would be out of sight.
Future<void> _submitFromBottomEdge(WidgetTester tester) async {
  await tester.pumpAndSettle();
  final Finder submit = find.byKey(const Key('ynSubmit'));
  await Scrollable.ensureVisible(tester.element(submit), alignment: 1);
  await tester.pumpAndSettle();
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

String _fieldText(WidgetTester tester, String key) =>
    tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

/// A phone as small as the oldest supported one.
void _smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 20, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 20, bottom: 34);
  addTearDown(tester.view.reset);
}

Future<void> _openKeyboard(WidgetTester tester) async {
  tester.view.viewInsets = const FakeViewPadding(bottom: 320);
  tester.view.padding = const FakeViewPadding(top: 20);
  await tester.pumpAndSettle();
}

Future<void> _pumpOnline(
    WidgetTester tester, RoomRepository repo, String code) async {
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      roomRepositoryProvider.overrideWithValue(repo),
      roomStoreProvider.overrideWithValue(_FakeStore()),
      hostSessionProvider
          .overrideWith((ref) => HostSessionNotifier()..setCode(code)),
      networkInfoProvider.overrideWithValue(_FakeLanNetworkInfoService()),
      embeddedServerProvider.overrideWithValue(_BoundServer(repo)),
      currencyPreferenceProvider.overrideWith(
          () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
      deviceCountryProvider.overrideWithValue('US'),
      roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HostScreen(),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('with players, the QR collapses into a room card and back',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'Jake');
    await _pumpOnline(tester, repo, code);

    expect(find.byType(RoomCodeCard), findsOneWidget);
    expect(find.byType(HostHero), findsNothing);
    expect(find.byType(BuyInsLegend), findsOneWidget);

    await tester.tap(find.byKey(const Key('showQr')));
    await tester.pump();
    expect(find.byType(HostHero), findsOneWidget);
    expect(find.byType(RoomCodeCard), findsNothing);

    final Finder hide = find.byKey(const Key('hideQr'));
    await tester.scrollUntilVisible(hide, 100,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(hide);
    await tester.pump();
    // Back to the top: reaching the button scrolled the card off this surface.
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.byType(RoomCodeCard), findsOneWidget);
    expect(find.byType(HostHero), findsNothing);
  });

  testWidgets('an empty room shows the full QR hero', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await _pumpOnline(tester, repo, code);

    expect(find.byType(HostHero), findsOneWidget);
    expect(find.byType(RoomCodeCard), findsNothing);
    expect(find.byKey(const Key('hideQr')), findsNothing);
    expect(find.byType(BuyInsLegend), findsNothing);
  });

  testWidgets('guests who joined by QR with no numbers keep the hero up',
      (tester) async {
    final (repo, code) = await _newRoom();
    await repo.joinRoom(code: code, name: 'Jake', fromBrowser: true);
    await repo.joinRoom(code: code, name: 'Amy', fromBrowser: true);
    await _pumpOnline(tester, repo, code);

    expect(find.byType(HostHero), findsOneWidget);
    expect(find.byType(RoomCodeCard), findsNothing);
    expect(find.byKey(const Key('hideQr'), skipOffstage: false), findsNothing);
  });

  testWidgets('one submission collapses the QR', (tester) async {
    final (repo, code) = await _newRoom();
    await repo.joinRoom(code: code, name: 'Jake', fromBrowser: true);
    await repo.joinRoom(code: code, name: 'Amy', fromBrowser: true);
    await repo.submitPlayer(
        code: code, name: 'Amy', buyInCount: 1, remainingChips: 1000);
    await _pumpOnline(tester, repo, code);

    expect(find.byType(RoomCodeCard), findsOneWidget);
    expect(find.byType(HostHero), findsNothing);
  });

  testWidgets('a hand-typed player collapses the QR', (tester) async {
    final (repo, code) = await _newRoom();
    await repo.joinRoom(code: code, name: 'Jake', fromBrowser: true);
    await repo.joinRoom(code: code, name: 'Amy');
    await _pumpOnline(tester, repo, code);

    expect(find.byType(RoomCodeCard), findsOneWidget);
    expect(find.byType(HostHero), findsNothing);
  });

  testWidgets('host screen shows all players in roster + Settle',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    // Three players submitted (host is now just another roster row).
    await repo.joinRoom(code: code, name: 'William');
    await repo.submitPlayer(
        code: code, name: 'William', buyInCount: 1, remainingChips: 1200);
    await repo.joinRoom(code: code, name: 'Jake');
    await repo.submitPlayer(
        code: code, name: 'Jake', buyInCount: 1, remainingChips: 0);
    await repo.joinRoom(code: code, name: 'Amy');
    await repo.submitPlayer(
        code: code, name: 'Amy', buyInCount: 1, remainingChips: 1800);

    await _pumpOffline(tester, repo, code);

    // Scroll the ListView down so the roster rows enter the viewport.
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();

    // All three players present in the roster — the host (William) is now just
    // another row, no longer excluded (may be off-screen in the ListView).
    expect(find.text('William', skipOffstage: false), findsOneWidget);
    expect(find.text('Jake', skipOffstage: false), findsOneWidget);
    expect(find.text('Amy', skipOffstage: false), findsOneWidget);

    // Settle lives in the pinned bottom bar — always visible, no scrolling.
    expect(find.text('Settle'), findsWidgets);
  });

  // Regression: when the server never bound, _resolveJoinUrl bailed out before
  // arming the timeout, so the screen sat on the loader forever with no error
  // and no retry. The host must still be able to run the game by hand.
  testWidgets(
      'server that never bound shows the WiFi error, not an endless loader',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );

    await _pumpOffline(tester, repo, code);

    expect(find.byType(WifiErrorPanel), findsOneWidget);
    expect(find.byType(BrandedLoader), findsNothing);

    // The whole game is still playable by hand: the add-player button is there.
    expect(find.text('Add player', skipOffstage: false), findsWidgets);
    expect(find.text('Settle'), findsWidgets);
  });

  testWidgets('add players one after another without reopening the sheet',
      (tester) async {
    final (repo, code) = await _newRoom();
    await _pumpOffline(tester, repo, code);
    expect(find.byType(YourNumbersForm), findsNothing);

    await _openAddSheet(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('NAME'), findsOneWidget);

    await tester.tap(find.byKey(const Key('stepperPlus')));
    await _fillAndSubmit(tester, name: 'Alice', chips: '1500');
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Added Alice'), findsOneWidget);
    expect(_fieldText(tester, 'ynName'), isEmpty);
    expect(_fieldText(tester, 'ynChips'), isEmpty);
    expect(
        find.descendant(
            of: find.byType(StepperField), matching: find.text('1')),
        findsOneWidget);

    await _fillAndSubmit(tester, name: 'Bob', chips: '500');
    expect(find.text('Added Bob'), findsOneWidget);

    final players = repo.snapshot(code)!.players;
    expect(players.map((p) => p.name), ['Alice', 'Bob']);
    expect(players.first.submission!.buyInCount, 2);
    expect(players.last.submission!.buyInCount, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(RoomDefaults(prefs).hostName, 'Alice');
    // The roster behind the sheet followed.
    expect(find.text('Roster (2)', skipOffstage: false), findsOneWidget);
  });

  testWidgets('joined group: its names join the chips, cached first then fresh',
      (tester) async {
    final (repo, code) = await _newRoom(['Jake']);
    final prefs = await SharedPreferences.getInstance();
    final settings = GroupSettings(prefs);
    await settings.join(
        GroupLink.parse('https://colorup.example.com/j/abc#KEY1')!,
        groupName: 'G');
    await settings.setGroupNames(['Ian', 'jake']);
    final Completer<http.Response> reply = Completer<http.Response>();
    final List<String> asked = <String>[];
    await _pumpOffline(tester, repo, code,
        store: _FakeStore(settled: [
          _pastGame(['Jake', 'amy']),
        ]),
        extra: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          httpClientProvider.overrideWithValue(MockClient((req) {
            asked.add(req.url.path);
            return reply.future;
          })),
        ]);
    await _openAddSheet(tester);
    // Cached at once; Jake is in the room under any spelling.
    expect(
        tester
            .widgetList<ActionChip>(find.byType(ActionChip))
            .map((c) => (c.label as Text).data),
        ['amy', 'Ian']);
    expect(asked, ['/api/g/abc/names']);

    reply.complete(http.Response(
        jsonEncode({
          'names': ['Amy', 'Zeyu', 'Ian']
        }),
        200));
    await tester.pumpAndSettle();
    // Fresh names; the phone's 'amy' takes the group spelling.
    expect(
        tester
            .widgetList<ActionChip>(find.byType(ActionChip))
            .map((c) => (c.label as Text).data),
        ['Amy', 'Zeyu', 'Ian']);
    await _tapInSheet(tester, find.widgetWithText(ActionChip, 'Zeyu'));
    expect(_fieldText(tester, 'ynName'), 'Zeyu');
  });

  testWidgets('a past-name chip fills the name; present players are left out',
      (tester) async {
    final (repo, code) = await _newRoom(['Jake']);
    await _pumpOffline(tester, repo, code,
        store: _FakeStore(settled: [
          _pastGame(['Jake', 'Amy', 'Bob']),
          _pastGame(['Amy']),
        ]));
    await _openAddSheet(tester);

    expect(find.byType(ActionChip), findsNWidgets(2));
    expect(find.widgetWithText(ActionChip, 'Jake'), findsNothing);

    await _tapInSheet(tester, find.widgetWithText(ActionChip, 'Amy'));
    expect(_fieldText(tester, 'ynName'), 'Amy');

    await _fillAndSubmit(tester, chips: '900');
    expect(repo.snapshot(code)!.players.last.name, 'Amy');
    expect(find.widgetWithText(ActionChip, 'Amy'), findsNothing);
    expect(find.widgetWithText(ActionChip, 'Bob'), findsOneWidget);
  });

  testWidgets('unreadable history just means no chips', (tester) async {
    final (repo, code) = await _newRoom();
    await _pumpOffline(tester, repo, code, store: _FakeStore(fails: true));
    await _openAddSheet(tester);
    expect(find.byType(YourNumbersForm), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('a duplicate add shows the error in the sheet', (tester) async {
    final (repo, code) = await _newRoom(['Jake']);
    await _pumpOffline(tester, repo, code);
    await _openAddSheet(tester);

    await _fillAndSubmit(tester, name: 'jake', chips: '100');
    expect(
        find.descendant(
            of: find.byType(BottomSheet), matching: find.text('Name taken')),
        findsOneWidget);
    expect(_fieldText(tester, 'ynName'), 'jake');
    expect(repo.snapshot(code)!.players, hasLength(1));

    await _fillAndSubmit(tester, name: 'Amy');
    expect(find.text('Name taken'), findsNothing);
    expect(find.text('Added Amy'), findsOneWidget);
  });

  testWidgets('renaming from the edit sheet updates the roster and host name',
      (tester) async {
    final (repo, code) = await _newRoom(['Jake', 'Amy']);
    final prefs = await SharedPreferences.getInstance();
    await RoomDefaults(prefs).saveHostName('Jake');
    await _pumpOffline(tester, repo, code);

    await _openEditSheet(tester, 'Jake');
    expect(find.text("Edit Jake's numbers"), findsOneWidget);
    expect(find.text('NAME'), findsOneWidget);
    await _fillAndSubmit(tester, name: '  Jacob ', chips: '1200');

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Jacob'), findsOneWidget);
    expect(find.text('Jake'), findsNothing);
    final p = repo.snapshot(code)!.players.first;
    expect(p.name, 'Jacob');
    expect(p.submission!.remainingChips, 1200);
    expect(RoomDefaults(prefs).hostName, 'Jacob');
  });

  testWidgets('renaming someone else leaves the host name alone',
      (tester) async {
    final (repo, code) = await _newRoom(['Jake', 'Amy']);
    final prefs = await SharedPreferences.getInstance();
    await RoomDefaults(prefs).saveHostName('Jake');
    await _pumpOffline(tester, repo, code);

    await _openEditSheet(tester, 'Amy');
    await _fillAndSubmit(tester, name: 'Amelia');
    expect(repo.snapshot(code)!.players.last.name, 'Amelia');
    expect(RoomDefaults(prefs).hostName, 'Jake');
  });

  testWidgets('renaming to a taken name keeps the sheet open with the error',
      (tester) async {
    final (repo, code) = await _newRoom(['Jake', 'Amy']);
    await _pumpOffline(tester, repo, code);

    await _openEditSheet(tester, 'Jake');
    await _fillAndSubmit(tester, name: 'amy', chips: '1');

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(BottomSheet), matching: find.text('Name taken')),
        findsOneWidget);
    final p = repo.snapshot(code)!.players.first;
    expect(p.name, 'Jake');
    expect(p.submission!.remainingChips, 1000);
  });

  testWidgets('an empty name in the edit sheet does nothing', (tester) async {
    final (repo, code) = await _newRoom(['Jake']);
    await _pumpOffline(tester, repo, code);

    await _openEditSheet(tester, 'Jake');
    await _fillAndSubmit(tester, name: '  ', chips: '1');

    expect(find.byType(BottomSheet), findsOneWidget);
    final p = repo.snapshot(code)!.players.single;
    expect(p.name, 'Jake');
    expect(p.submission!.remainingChips, 1000);
  });

  testWidgets('a waiting player can be renamed without entering chips',
      (tester) async {
    final (repo, code) = await _newRoom(['Amy']);
    await repo.joinRoom(code: code, name: 'Jake', fromBrowser: true);
    await _pumpOffline(tester, repo, code);

    await _openEditSheet(tester, 'Jake');
    await _fillAndSubmit(tester, name: 'Jacob');

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Jacob'), findsOneWidget);
    final p = repo.snapshot(code)!.players.last;
    expect(p.name, 'Jacob');
    expect(p.formerNames, ['Jake']);
    expect(p.submission, isNull);
  });

  testWidgets('Update on a waiting player with nothing changed just closes',
      (tester) async {
    final (repo, code) = await _newRoom();
    await repo.joinRoom(code: code, name: 'Jake');
    await _pumpOffline(tester, repo, code);

    await _openEditSheet(tester, 'Jake');
    await _fillAndSubmit(tester);

    expect(find.byType(BottomSheet), findsNothing);
    final p = repo.snapshot(code)!.players.single;
    expect(p.name, 'Jake');
    expect(p.submission, isNull);
  });

  for (final (String what, String? newName) in [
    ('alone', null),
    ('with a rename', 'Jacob'),
  ]) {
    testWidgets('changed buy-ins $what are not dropped when chips are empty',
        (tester) async {
      final (repo, code) = await _newRoom();
      await repo.joinRoom(code: code, name: 'Jake', fromBrowser: true);
      await _pumpOffline(tester, repo, code);

      await _openEditSheet(tester, 'Jake');
      await tester.tap(find.byKey(const Key('stepperPlus')));
      await _fillAndSubmit(tester, name: newName);

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(
          find.text('Enter remaining chips to save buy-ins'), findsOneWidget);
      final waiting = repo.snapshot(code)!.players.single;
      expect(waiting.name, 'Jake');
      expect(waiting.submission, isNull);

      await _fillAndSubmit(tester, chips: '500');
      expect(find.byType(BottomSheet), findsNothing);
      final saved = repo.snapshot(code)!.players.single;
      expect(saved.name, newName ?? 'Jake');
      expect(saved.submission!.buyInCount, 2);
      expect(saved.submission!.remainingChips, 500);
    });
  }

  testWidgets('a player with numbers cannot be saved with empty chips',
      (tester) async {
    final (repo, code) = await _newRoom(['Jake']);
    await _pumpOffline(tester, repo, code);

    await _openEditSheet(tester, 'Jake');
    await _fillAndSubmit(tester, name: 'Jacob', chips: '');

    expect(find.byType(BottomSheet), findsOneWidget);
    final p = repo.snapshot(code)!.players.single;
    expect(p.name, 'Jake');
    expect(p.submission!.remainingChips, 1000);
  });

  testWidgets('the add sheet still ignores empty chips', (tester) async {
    final (repo, code) = await _newRoom();
    await _pumpOffline(tester, repo, code);
    await _openAddSheet(tester);

    await _fillAndSubmit(tester, name: 'Jake');

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(_fieldText(tester, 'ynName'), 'Jake');
    expect(repo.snapshot(code)!.players, isEmpty);
  });

  testWidgets('the add sheet scrolls on a small phone with the keyboard open',
      (tester) async {
    _smallPhone(tester);
    final (repo, code) = await _newRoom(['Jake']);
    await _pumpOffline(tester, repo, code,
        store: _FakeStore(settled: [
          _pastGame([for (int i = 0; i < 8; i++) 'A rather long name $i'])
        ]));
    await _openAddSheet(tester);
    // Clear of the home indicator before the keyboard comes up.
    await tester.ensureVisible(find.byKey(const Key('ynSubmit')));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.byKey(const Key('ynSubmit'))).dy,
        lessThanOrEqualTo(568 - 34));

    await _openKeyboard(tester);
    await tester.enterText(find.byKey(const Key('ynName')), 'jake');
    await tester.enterText(find.byKey(const Key('ynChips')), '100');
    await _submitFromBottomEdge(tester);
    // The error below the button is scrolled above the keyboard.
    expect(tester.getBottomLeft(find.text('Name taken')).dy,
        lessThanOrEqualTo(568 - 320));

    await _fillAndSubmit(tester, name: 'Amy');
    // Back at the top for the next player.
    expect(tester.getBottomLeft(find.text('Added Amy')).dy,
        lessThanOrEqualTo(568 - 320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the edit sheet scrolls on a small phone with the keyboard open',
      (tester) async {
    _smallPhone(tester);
    final (repo, code) = await _newRoom(['Jake', 'Amy']);
    await _pumpOffline(tester, repo, code);
    await _openEditSheet(tester, 'Jake');
    await _openKeyboard(tester);

    await tester.enterText(find.byKey(const Key('ynName')), 'Amy');
    await _submitFromBottomEdge(tester);
    expect(tester.getBottomLeft(find.text('Name taken')).dy,
        lessThanOrEqualTo(568 - 320));
    expect(tester.takeException(), isNull);
  });
}
