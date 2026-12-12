import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'providers/app_providers.dart';
import 'providers/currency_provider.dart';
import 'providers/locale_provider.dart';
import 'services/currency_preference.dart';
import 'services/room_defaults.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Phone-first layouts; portrait only so the host screen and QR stay stable.
  await SystemChrome.setPreferredOrientations(
    <DeviceOrientation>[DeviceOrientation.portraitUp],
  );
  final prefs = await SharedPreferences.getInstance();

  final container = ProviderContainer(
    overrides: [
      localeProvider.overrideWith((_) => LocaleNotifier(prefs)),
      roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
      deviceCountryProvider.overrideWithValue(
        ui.PlatformDispatcher.instance.locale.countryCode,
      ),
      currencyPreferenceProvider.overrideWith(
        () => CurrencyPreferenceNotifier(CurrencyPreference(prefs)),
      ),
    ],
  );

  // Restore the active room (if any) before mounting the UI. If WiFi is
  // missing or the port is taken, swallow the server-start error so the
  // host still lands on the Hub and can troubleshoot from there.
  final store = container.read(roomStoreProvider);
  await store.migrateLegacy();
  final active = await store.loadActiveRoom();
  if (active != null) {
    container.read(roomRepositoryProvider).hydrate(active);
    container.read(hostSessionProvider.notifier).setCode(active.code);
    final server = container.read(embeddedServerProvider);
    if (server.port == null) {
      try {
        await server.start();
      } catch (_) {
        // Best-effort: app still boots without a live server.
      }
    }
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const ColorUpApp(),
    ),
  );
}
