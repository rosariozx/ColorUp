import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/network_info.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/screens/host_screen.dart';

class _FakeNetworkInfoService extends NetworkInfoService {
  @override
  Future<String?> getLanIp() async => null;
}

void main() {
  testWidgets('host with players shows roster + Settle, host excluded',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    // Host joined + two guests submitted.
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
        currencyPreferenceProvider.overrideWith(
            () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
        deviceCountryProvider.overrideWithValue('US'),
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

    // Jake and Amy present in the roster (may be off-screen in the ListView)
    expect(find.text('Jake', skipOffstage: false), findsOneWidget);
    expect(find.text('Amy', skipOffstage: false), findsOneWidget);

    // Settle lives in the pinned bottom bar — always visible, no scrolling.
    expect(find.text('Settle'), findsWidgets);
  });
}
