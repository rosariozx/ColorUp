import 'dart:convert';

import 'package:colorup/screens/owner/owner_players_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '_group_test_env.dart';

// Temporary players page (Task 3); Task 4 replaces it with the searchable
// list and rewrites these tests.
void main() {
  testWidgets('hidden players list; Show again calls unhide; undo shows names',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    expect(find.text('bo → Ann'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('unhide-zed')));
    await tester.pumpAndSettle();
    expect(env.calls, contains('DELETE /players/zed/hide'));
  });

  testWidgets('merge names from players, and undo', (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    expect(find.text('Hidden players stay hidden after merges are undone.'),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('merge-from')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Al (1 game)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('merge-to')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ann (3 games)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Merge'));
    await tester.pumpAndSettle();
    final r = env.requests.firstWhere(
        (r) => r.url.path.endsWith('/aliases') && r.method == 'POST');
    expect(jsonDecode(r.body), <String, Object?>{'from': 'al', 'to': 'ann'});
    await tester.tap(find.byKey(const ValueKey<String>('undo-bo')));
    await tester.pumpAndSettle();
    expect(env.calls, contains('DELETE /aliases/bo'));
  });

  testWidgets('hidden players are not offered in the pickers', (tester) async {
    await pumpOwner(tester, const OwnerPlayersScreen());
    await tester.tap(find.byKey(const ValueKey<String>('hide-player')));
    await tester.pumpAndSettle();
    expect(find.text('Zed (2 games)'), findsNothing);
  });

  testWidgets('anonymise player confirms and posts mode', (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    await tester.tap(find.byKey(const ValueKey<String>('hide-player')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ann (3 games)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('anonymise-player')));
    await tester.pumpAndSettle();
    expect(env.calls, isNot(contains('POST /players/ann/hide')));
    await confirmDialog(tester, 'Anonymise');
    final r = env.requests.firstWhere((r) => r.url.path.endsWith('/hide'));
    expect(jsonDecode(r.body), <String, Object?>{'mode': 'anonymise'});
  });

  testWidgets('hiding the selected player clears the selection',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    await tester.tap(find.byKey(const ValueKey<String>('hide-player')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ann (3 games)').last);
    await tester.pumpAndSettle();
    env.ahHidden = true; // the server now reports Ann as hidden
    await tester.tap(find.byKey(const ValueKey<String>('remove-player')));
    await tester.pumpAndSettle();
    await confirmDialog(tester, 'Remove');
    expect(tester.takeException(), isNull);
    expect(
        tester
            .widget<DropdownButton<String>>(
                find.byKey(const ValueKey<String>('hide-player')))
            .value,
        isNull);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey<String>('hidden-ann')),
            matching: find.text('Removed')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('unhide-ann')), findsOneWidget);
  });

  testWidgets('load failure shows a banner with retry', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.failing['GET /players'] = 500;
    await pumpOwner(tester, const OwnerPlayersScreen(), env: env);
    expect(find.byKey(const ValueKey<String>('retry-load')), findsOneWidget);
    env.failing.clear();
    await tester.tap(find.byKey(const ValueKey<String>('retry-load')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('retry-load')), findsNothing);
  });
}
