import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/currency_picker_button.dart';

void main() {
  testWidgets('shows current glyph; sheet picks an override', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    CurrencySymbol? picked;
    bool called = false;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currencyPreferenceProvider.overrideWith(
            () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
        deviceCountryProvider.overrideWithValue('US'),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CurrencyPickerButton(onPicked: (v) {
            called = true;
            picked = v;
          }),
        ),
      ),
    ));
    expect(find.text(r'$'), findsOneWidget);
    await tester.tap(find.byKey(const Key('currencyButton')));
    await tester.pumpAndSettle();
    expect(find.text('Auto'), findsOneWidget);
    await tester.tap(find.text('Yuan'));
    await tester.pumpAndSettle();
    expect(called, isTrue);
    expect(picked, CurrencySymbol.yuan);
  });
}
