import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/host_result_screen.dart';

import 'edit_helpers.dart';

void main() {
  testWidgets('shows winner, stats, standings, settle-up', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final repo = RoomRepository();
    final code = await repo.createRoom(
        startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar);
    for (final n in ['William', 'Jake', 'Mia']) {
      await repo.joinRoom(code: code, name: n);
    }
    await repo.submitPlayer(code: code, name: 'William', buyInCount: 1, remainingChips: 1800);
    await repo.submitPlayer(code: code, name: 'Jake', buyInCount: 1, remainingChips: 0);
    await repo.submitPlayer(code: code, name: 'Mia', buyInCount: 1, remainingChips: 1200);
    await repo.settleRoom(code: code);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await _prefs()),
        roomRepositoryProvider.overrideWithValue(repo),
        hostSessionProvider.overrideWith((ref) => HostSessionNotifier()..setCode(code)),
        currencyPreferenceProvider.overrideWith(
            () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
        deviceCountryProvider.overrideWithValue('US'),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HostResultScreen(),
      ),
    ));
    await tester.pump();

    expect(find.textContaining('All settled'), findsOneWidget);
    expect(find.text('William', skipOffstage: false), findsWidgets);
    expect(find.text('Settle up', skipOffstage: false), findsOneWidget);
  });

  testWidgets('Edit results opens the editor; Recalculate refreshes the result',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final repo = RoomRepository();
    final code = await repo.createRoom(
        startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar);
    for (final n in ['Alice', 'Bob']) {
      await repo.joinRoom(code: code, name: n);
    }
    await repo.submitPlayer(code: code, name: 'Alice', buyInCount: 1, remainingChips: 1500);
    await repo.submitPlayer(code: code, name: 'Bob', buyInCount: 1, remainingChips: 500);
    await repo.settleRoom(code: code);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await _prefs()),
        roomRepositoryProvider.overrideWithValue(repo),
        hostSessionProvider.overrideWith((ref) => HostSessionNotifier()..setCode(code)),
        currencyPreferenceProvider.overrideWith(
            () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
        deviceCountryProvider.overrideWithValue('US'),
        roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HostResultScreen(),
      ),
    ));
    await tester.pump();

    await tester.tap(find.byTooltip('Edit results'));
    await tester.pumpAndSettle();
    await editChips(tester, 'Alice', 1800);
    await editChips(tester, 'Bob', 200);
    await tester.tap(find.text('Recalculate'));
    await tester.pumpAndSettle();

    expect(find.byType(HostResultScreen), findsOneWidget);
    expect(repo.snapshot(code)!.settlement!.transfers.single.amount, 16.0);
    expect(find.textContaining('16', skipOffstage: false), findsWidgets);
  });
}

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return SharedPreferences.getInstance();
}
