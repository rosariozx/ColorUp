import 'dart:ui' as ui;
import 'package:flutter/material.dart';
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
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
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
      child: const ColorUpApp(),
    ),
  );
}
