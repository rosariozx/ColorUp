import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/providers/locale_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/embedded_server.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/create_room_screen.dart';
import 'package:colorup/widgets/chip_mark.dart';

/// Stands in for a device with no usable local network: binding always fails
/// and `port` therefore stays null.
class _UnbindableServer extends ColorUpServer {
  _UnbindableServer(super.repo);
  @override
  Future<void> start({InternetAddress? address, int port = 0}) async {
    throw const SocketException('local network unavailable');
  }
}

Future<void> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localeProvider.overrideWith((ref) => LocaleNotifier(prefs)),
      roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
      currencyPreferenceProvider.overrideWith(
          () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
      deviceCountryProvider.overrideWithValue('US'),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const CreateRoomScreen(),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('shows hero, prefilled fields, and a live derived rate', (tester) async {
    await _pump(tester);
    expect(find.byType(ChipMark), findsOneWidget);
    expect(find.text('ColorUp'), findsOneWidget);
    expect(find.textContaining('50 chips ='), findsOneWidget);
  });

  testWidgets('invalid buy-in price shows an inline error', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byKey(const Key('buyInPriceField')), '0');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('createRoomButton')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('createRoomButton')));
    await tester.pump();
    expect(find.text('Enter a value greater than 0.'), findsOneWidget);
  });

  // Regression: a server that can't bind (no WiFi, port taken, Local Network
  // permission denied) used to abort room creation entirely, stranding the host
  // on this screen with no way to reach the roster, settle, or results.
  testWidgets('still creates the room and navigates when the server cannot bind',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = RoomRepository();

    final router = GoRouter(routes: <RouteBase>[
      GoRoute(path: '/', builder: (_, __) => const CreateRoomScreen()),
      GoRoute(
          path: '/room',
          builder: (_, __) => const Scaffold(body: Text('ROOM SCREEN'))),
    ]);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        localeProvider.overrideWith((ref) => LocaleNotifier(prefs)),
        roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
        currencyPreferenceProvider.overrideWith(
            () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
        deviceCountryProvider.overrideWithValue('US'),
        roomRepositoryProvider.overrideWithValue(repo),
        embeddedServerProvider.overrideWithValue(_UnbindableServer(repo)),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));

    await tester.scrollUntilVisible(
      find.byKey(const Key('createRoomButton')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('createRoomButton')));
    await tester.pumpAndSettle();

    expect(find.text('ROOM SCREEN'), findsOneWidget);
  });
}
