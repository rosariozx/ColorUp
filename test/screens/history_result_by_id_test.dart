import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/history_result_screen.dart';
import 'package:colorup/theme/app_theme.dart';

import 'history_screen_test.dart' show FakeStore, makeSettled;

void main() {
  testWidgets('result screen opens the game with the given id, not the code',
      (tester) async {
    final a = makeSettled('1234', 10, id: 'game-a');
    final b = Room.fromJson(makeSettled('1234', 20, id: 'game-b')
        .toJson()
        .map((k, v) => MapEntry(k, v)));
    final json = b.toJson();
    for (final p in json['players'] as List) {
      (p as Map)['name'] = 'Zed${p['name']}';
    }
    (json['settlement'] as Map)['transfers'] = <Map<String, dynamic>>[
      <String, dynamic>{'from': 'ZedBob', 'to': 'ZedAlice', 'amount': 10.0},
    ];
    final b2 = Room.fromJson(json);
    final store = FakeStore(<Room>[a, b2]);
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(await _prefs()),roomStoreProvider.overrideWithValue(store)],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HistoryResultScreen(id: 'game-b'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('ZedAlice'), findsWidgets);
    expect(find.text('Alice'), findsNothing);
  });
}

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return SharedPreferences.getInstance();
}
