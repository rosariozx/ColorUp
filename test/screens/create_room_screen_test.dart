import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/providers/locale_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/create_room_screen.dart';
import 'package:colorup/widgets/chip_mark.dart';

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
}
