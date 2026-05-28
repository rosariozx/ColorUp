import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/host_result_screen.dart';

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
}
