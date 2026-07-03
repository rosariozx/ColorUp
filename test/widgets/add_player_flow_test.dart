import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/your_numbers_form.dart';

void main() {
  testWidgets('two adds create two players via the repo', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000, chipsPerUnit: 50, currencySymbol: CurrencySymbol.dollar);

    int gen = 0;
    Future<void> add(String name, int buyIns, int chips) async {
      await repo.joinRoom(code: code, name: name);
      await repo.submitPlayer(
          code: code, name: name, buyInCount: buyIns, remainingChips: chips);
      gen += 1;
    }

    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(builder: (ctx, setState) {
            return KeyedSubtree(
              key: ValueKey<int>(gen),
              child: YourNumbersForm(
                config: const RoomConfig(
                  startingAmount: 1000, chipsPerUnit: 50,
                  currencySymbol: CurrencySymbol.dollar),
                submitLabel: 'Add to roster',
                onSubmit: (n, b, c) async { await add(n, b, c); setState(() {}); },
              ),
            );
          }),
        ),
      ),
    ));

    await tester.enterText(find.byKey(const Key('ynName')), 'Alice');
    await tester.enterText(find.byKey(const Key('ynChips')), '1500');
    await tester.tap(find.byKey(const Key('ynSubmit')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('ynName')), 'Bob');
    await tester.enterText(find.byKey(const Key('ynChips')), '500');
    await tester.tap(find.byKey(const Key('ynSubmit')));
    await tester.pumpAndSettle();

    expect(repo.snapshot(code)!.players.map((p) => p.name), <String>['Alice', 'Bob']);
  });
}
