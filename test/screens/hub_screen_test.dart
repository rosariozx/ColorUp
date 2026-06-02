import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/providers/locale_provider.dart';
import 'package:colorup/screens/hub_screen.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/theme/app_theme.dart';

void main() {
  Future<void> pump(WidgetTester tester, {String? activeCode}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localeProvider.overrideWith((ref) => LocaleNotifier(prefs)),
        currencyPreferenceProvider.overrideWith(
            () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
        deviceCountryProvider.overrideWithValue('US'),
        if (activeCode != null)
          hostSessionProvider.overrideWith(
            (ref) => HostSessionNotifier()..setCode(activeCode),
          ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HubScreen(),
      ),
    ));
    // Use a fixed duration instead of pumpAndSettle to avoid timing out on
    // the ResumeBanner's repeating pulse animation.
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('shows Create / Join / History buttons', (tester) async {
    await pump(tester);
    expect(find.text('Create room'), findsOneWidget);
    expect(find.text('Join'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
  });

  testWidgets('no Resume banner when no active room', (tester) async {
    await pump(tester);
    expect(find.textContaining('Room #'), findsNothing);
  });

  testWidgets('shows Resume banner when hostSession.code is set',
      (tester) async {
    await pump(tester, activeCode: '1234');
    expect(find.textContaining('1234'), findsWidgets);
  });
}
