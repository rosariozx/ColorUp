import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/embedded_server.dart';
import 'package:colorup/services/network_info.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/host_screen.dart';
import 'package:colorup/widgets/branded_loader.dart';
import 'package:colorup/widgets/buy_in_pill.dart';
import 'package:colorup/widgets/host_hero.dart';
import 'package:colorup/widgets/room_code_card.dart';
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

Future<void> _pumpOnline(
    WidgetTester tester, RoomRepository repo, String code) async {
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      roomRepositoryProvider.overrideWithValue(repo),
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

  testWidgets('host screen shows all players in roster + Settle',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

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

    await tester.pumpWidget(ProviderScope(
      overrides: [
        roomRepositoryProvider.overrideWithValue(repo),
        hostSessionProvider.overrideWith(
            (ref) => HostSessionNotifier()..setCode(code)),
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
  testWidgets('server that never bound shows the WiFi error, not an endless loader',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        roomRepositoryProvider.overrideWithValue(repo),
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

    expect(find.byType(WifiErrorPanel), findsOneWidget);
    expect(find.byType(BrandedLoader), findsNothing);

    // The whole game is still playable by hand: the add-player card is there.
    expect(find.text('Add player', skipOffstage: false), findsWidgets);
    expect(find.text('Settle'), findsWidgets);
  });

  testWidgets('add-player form stays collapsed until its button is tapped',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        roomRepositoryProvider.overrideWithValue(repo),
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

    expect(find.byType(YourNumbersForm), findsNothing);

    final Finder add = find.byKey(const Key('addPlayerButton'));
    await tester.scrollUntilVisible(add, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('ynName')), 'Alice');
    await tester.enterText(find.byKey(const Key('ynChips')), '1500');
    await tester.ensureVisible(find.byKey(const Key('ynSubmit')));
    await tester.tap(find.byKey(const Key('ynSubmit')));
    await tester.pumpAndSettle();

    expect(repo.snapshot(code)!.players.single.name, 'Alice');
    expect(find.byType(YourNumbersForm), findsNothing);
  });
}
