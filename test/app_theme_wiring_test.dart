import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/app.dart';
import 'package:colorup/theme/app_colors.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/providers/locale_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/room_defaults.dart';

void main() {
  testWidgets('app wires light+dark themes following the OS', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localeProvider.overrideWith((ref) => LocaleNotifier(prefs)),
          roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
          currencyPreferenceProvider.overrideWith(
              () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
          deviceCountryProvider.overrideWithValue('US'),
        ],
        child: const ColorUpApp(),
      ),
    );
    await tester.pump();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.system);
    expect(app.theme!.scaffoldBackgroundColor, AppColors.bgLight);
    expect(app.darkTheme!.scaffoldBackgroundColor, AppColors.bgDark);
  });
}
