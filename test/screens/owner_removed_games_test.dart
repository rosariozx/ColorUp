import 'dart:async';

import 'package:colorup/models/room.dart';
import 'package:colorup/screens/owner/owner_removed_games_screen.dart';
import 'package:colorup/widgets/group_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '_group_test_env.dart';

ValueKey<String> _k(String s) => ValueKey<String>(s);

const Widget _dollar = OwnerRemovedGamesScreen(currency: CurrencySymbol.dollar);

void main() {
  testWidgets('each removed game shows its date, players and winner',
      (tester) async {
    await pumpOwner(tester, _dollar);
    expect(find.text('Removed games'), findsOneWidget);
    // 2026-11-01 is a Sunday.
    expect(find.text('Sunday, November 1, 2026'), findsOneWidget);
    expect(find.text('2 players · ▲ Zed +\$15.00'), findsOneWidget);
    expect(find.text('Restores the last version uploaded before removal.'),
        findsOneWidget);
    expect(tester.widget<PillButton>(find.byKey(_k('restore-r1'))).kind,
        PillKind.tinted);
  });

  testWidgets('the winner uses the group currency', (tester) async {
    await pumpOwner(
        tester, const OwnerRemovedGamesScreen(currency: CurrencySymbol.yuan));
    expect(find.text('2 players · ▲ Zed +¥15.00'), findsOneWidget);
  });

  testWidgets('without a winner the subtitle lists the names', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.removed = <Map<String, Object?>>[
      <String, Object?>{
        'id': 'r2',
        'date': '2026-10-03',
        'players': <Object?>[
          <String, Object?>{'name': 'Al', 'netCents': 0, 'buyIns': 1},
          <String, Object?>{'name': 'Bo', 'netCents': 0, 'buyIns': 1},
        ],
      },
    ];
    await pumpOwner(tester, _dollar, env: env);
    expect(find.text('2 players · Al, Bo'), findsOneWidget);
  });

  testWidgets('a game with nobody left shows just the count', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.removed = <Map<String, Object?>>[
      <String, Object?>{
        'id': 'r3',
        'date': '2026-10-03',
        'players': <Object?>[]
      },
    ];
    await pumpOwner(tester, _dollar, env: env);
    expect(find.text('0 players'), findsOneWidget);
  });

  testWidgets('an anonymised winner reads Player N, localised', (tester) async {
    Future<GroupTestEnv> anonEnv() async {
      final env = await groupTestEnv(owner: true);
      env.removed = <Map<String, Object?>>[
        <String, Object?>{
          'id': 'r4',
          'date': '2026-10-03',
          'players': <Object?>[
            <String, Object?>{
              'key': 'anon:2',
              'name': 'Player 2',
              'netCents': 900,
              'buyIns': 1
            },
            <String, Object?>{
              'key': 'bo',
              'name': 'Bo',
              'netCents': -900,
              'buyIns': 1
            },
          ],
        },
      ];
      return env;
    }

    await pumpOwner(tester, _dollar, env: await anonEnv());
    expect(find.text('2 players · ▲ Player 2 +\$9.00'), findsOneWidget);
    await pumpOwner(tester, _dollar,
        env: await anonEnv(), locale: const Locale('zh'));
    expect(find.textContaining('▲ 玩家 2 +\$9.00'), findsOneWidget);
  });

  testWidgets('Restore restores and reloads', (tester) async {
    final env = await pumpOwner(tester, _dollar);
    env.removed = <Map<String, Object?>>[];
    await tester.tap(find.byKey(_k('restore-r1')));
    await tester.pumpAndSettle();
    expect(env.calls, contains('POST /games/r1/restore'));
    expect(find.byKey(_k('restore-r1')), findsNothing);
    expect(find.text('No removed games.'), findsOneWidget);
  });

  testWidgets('Restore ignores taps while the request is in flight',
      (tester) async {
    final env = await pumpOwner(tester, _dollar);
    final hold = env.holds['POST /games/r1/restore'] = Completer<void>();
    await tester.tap(find.byKey(_k('restore-r1')));
    await tester.pump();
    await tester.tap(find.byKey(_k('restore-r1')));
    await tester.pump();
    hold.complete();
    await tester.pumpAndSettle();
    expect(env.calls.where((c) => c == 'POST /games/r1/restore').length, 1);
  });

  testWidgets('Restore that fails shows a message', (tester) async {
    final env = await pumpOwner(tester, _dollar);
    env.throwing.add('POST /games/r1/restore');
    await tester.tap(find.byKey(_k('restore-r1')));
    await tester.pumpAndSettle();
    expect(find.text(groupFailText), findsOneWidget);
  });

  testWidgets('load failure shows a banner with retry', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.throwing.add('GET /removed');
    await pumpOwner(tester, _dollar, env: env);
    expect(find.byKey(_k('retry-load')), findsOneWidget);
    env.throwing.clear();
    await tester.tap(find.byKey(_k('retry-load')));
    await tester.pumpAndSettle();
    expect(find.byKey(_k('retry-load')), findsNothing);
    expect(find.byKey(_k('restore-r1')), findsOneWidget);
  });
}
