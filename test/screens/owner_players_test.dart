import 'dart:convert';

import 'package:colorup/screens/owner/owner_players_screen.dart';
import 'package:colorup/widgets/group_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '_group_test_env.dart';

ValueKey<String> _k(String s) => ValueKey<String>(s);

/// 23 visible players `Player 01`..`Player 23` (games = number) and one
/// hidden `Ghost` with the most games.
List<Map<String, Object?>> _many() => <Map<String, Object?>>[
      for (int i = 1; i <= 23; i++)
        <String, Object?>{
          'key': 'p$i',
          'name': 'Player ${i.toString().padLeft(2, '0')}',
          'games': i,
        },
      <String, Object?>{
        'key': 'ghost',
        'name': 'Ghost',
        'games': 99,
        'hidden': 'anonymise'
      },
    ];

Future<GroupTestEnv> _manyEnv() async {
  final GroupTestEnv env = await groupTestEnv(owner: true);
  env.players = _many();
  return env;
}

Future<void> _openSheet(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(_k('player-$key')));
  await tester.pumpAndSettle();
}

Future<void> _tapInSheet(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(_k(key)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the top 5 by games with an info line when more exist',
      (tester) async {
    await pumpOwner(tester, const OwnerPlayersScreen(), env: await _manyEnv());
    expect(find.text('Search 23 players'), findsOneWidget);
    expect(find.text('Most games first'), findsOneWidget);
    for (int i = 19; i <= 23; i++) {
      expect(find.byKey(_k('player-p$i')), findsOneWidget);
    }
    expect(find.byKey(_k('player-p18')), findsNothing);
    expect(find.byKey(_k('player-ghost')), findsNothing);
    expect(find.text('23 games'), findsOneWidget);
    expect(find.text('Showing 5 of 23. Type to find anyone.'), findsOneWidget);
    // Order: most games first.
    final double y23 = tester.getTopLeft(find.byKey(_k('player-p23'))).dy;
    final double y19 = tester.getTopLeft(find.byKey(_k('player-p19'))).dy;
    expect(y23, lessThan(y19));
  });

  testWidgets('no info line with 5 or fewer players; avatar shows initial',
      (tester) async {
    await pumpOwner(tester, const OwnerPlayersScreen());
    expect(find.text('Search 2 players'), findsOneWidget);
    expect(find.textContaining('Type to find anyone'), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(_k('player-ann')), matching: find.text('A')),
        findsOneWidget);
    expect(find.text('3 games'), findsOneWidget);
    expect(find.text('1 game'), findsOneWidget);
  });

  testWidgets('search filters all visible players, trims, ignores case',
      (tester) async {
    await pumpOwner(tester, const OwnerPlayersScreen(), env: await _manyEnv());
    await tester.enterText(find.byKey(_k('player-search')), '  PLAYER 0 ');
    await tester.pumpAndSettle();
    for (int i = 1; i <= 9; i++) {
      expect(find.byKey(_k('player-p$i')), findsOneWidget);
    }
    expect(find.byKey(_k('player-p10')), findsNothing);
    expect(find.textContaining('Type to find anyone'), findsNothing);

    await tester.enterText(find.byKey(_k('player-search')), 'gho');
    await tester.pumpAndSettle();
    expect(find.byKey(_k('player-ghost')), findsNothing);
    expect(find.text('No players match'), findsOneWidget);

    await tester.enterText(find.byKey(_k('player-search')), '');
    await tester.pumpAndSettle();
    expect(find.byKey(_k('player-p23')), findsOneWidget);
    expect(find.text('No players match'), findsNothing);
  });

  testWidgets('a single player: singular search hint, no info line',
      (tester) async {
    final GroupTestEnv env = await groupTestEnv(owner: true);
    env.players = <Map<String, Object?>>[
      <String, Object?>{'key': 'solo', 'name': 'Solo', 'games': 1},
    ];
    await pumpOwner(tester, const OwnerPlayersScreen(), env: env);
    expect(find.text('Search 1 player'), findsOneWidget);
    expect(find.byKey(_k('player-solo')), findsOneWidget);
    expect(find.textContaining('Showing'), findsNothing);
  });

  testWidgets('120 players: top 5 shown; a query narrows correctly',
      (tester) async {
    final GroupTestEnv env = await groupTestEnv(owner: true);
    env.players = <Map<String, Object?>>[
      for (int i = 1; i <= 120; i++)
        <String, Object?>{
          'key': 'm$i',
          'name': 'Member ${i.toString().padLeft(3, '0')}',
          'games': i,
        },
    ];
    await pumpOwner(tester, const OwnerPlayersScreen(), env: env);
    expect(find.text('Search 120 players'), findsOneWidget);
    for (int i = 116; i <= 120; i++) {
      expect(find.byKey(_k('player-m$i')), findsOneWidget);
    }
    expect(find.byKey(_k('player-m115')), findsNothing);
    expect(find.text('Showing 5 of 120. Type to find anyone.'), findsOneWidget);

    await tester.enterText(find.byKey(_k('player-search')), 'member 10');
    await tester.pumpAndSettle();
    // Member 100..109.
    for (int i = 100; i <= 109; i++) {
      expect(find.byKey(_k('player-m$i')), findsOneWidget);
    }
    expect(find.byKey(_k('player-m10')), findsNothing); // Member 010
    expect(find.byKey(_k('player-m120')), findsNothing);
    expect(find.textContaining('Showing'), findsNothing);

    await tester.enterText(find.byKey(_k('player-search')), 'member 077');
    await tester.pumpAndSettle();
    expect(find.byKey(_k('player-m77')), findsOneWidget);
    expect(find.byType(NavRow), findsOneWidget);
  });

  testWidgets('no players at all shows an empty note', (tester) async {
    final GroupTestEnv env = await groupTestEnv(owner: true);
    env.players = <Map<String, Object?>>[];
    await pumpOwner(tester, const OwnerPlayersScreen(), env: env);
    expect(find.text('No players on the scoreboard yet.'), findsOneWidget);
  });

  testWidgets('player sheet shows header and actions', (tester) async {
    await pumpOwner(tester, const OwnerPlayersScreen());
    await _openSheet(tester, 'ann');
    final Finder sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    expect(
        find.descendant(of: sheet, matching: find.text('Ann')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('3 games')),
        findsOneWidget);
    expect(find.text('Merge into another name…'), findsOneWidget);
    expect(find.text('Anonymise'), findsOneWidget);
    expect(find.text('Remove from scoreboard'), findsOneWidget);
  });

  testWidgets('merge flow: picker excludes source and hidden, confirm, alias',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    await _openSheet(tester, 'ann');
    await _tapInSheet(tester, 'merge-player');
    expect(find.byKey(_k('merge-to-ann')), findsNothing);
    expect(find.byKey(_k('merge-to-zed')), findsNothing);
    expect(find.byKey(_k('merge-to-al')), findsOneWidget);
    await _tapInSheet(tester, 'merge-to-al');
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Merge Ann into Al?'), findsOneWidget);
    expect(env.calls, isNot(contains('POST /aliases')));
    await confirmDialog(tester, 'Merge');
    final r = env.requests.firstWhere(
        (r) => r.url.path.endsWith('/aliases') && r.method == 'POST');
    expect(jsonDecode(r.body), <String, Object?>{'from': 'ann', 'to': 'al'});
    expect(env.calls.where((c) => c == 'GET /players').length, 2);
  });

  testWidgets('merge picker: search and top-5 rule, hidden never offered',
      (tester) async {
    await pumpOwner(tester, const OwnerPlayersScreen(), env: await _manyEnv());
    await _openSheet(tester, 'p23');
    await _tapInSheet(tester, 'merge-player');
    expect(find.text('Search 22 players'), findsOneWidget);
    expect(find.byKey(_k('merge-to-p23')), findsNothing);
    for (int i = 18; i <= 22; i++) {
      expect(find.byKey(_k('merge-to-p$i')), findsOneWidget);
    }
    expect(find.byKey(_k('merge-to-p17')), findsNothing);
    expect(find.text('Showing 5 of 22. Type to find anyone.'), findsOneWidget);
    await tester.enterText(find.byKey(_k('merge-search')), 'player 2');
    await tester.pumpAndSettle();
    expect(find.byKey(_k('merge-to-p20')), findsOneWidget);
    expect(find.byKey(_k('merge-to-p22')), findsOneWidget);
    expect(find.byKey(_k('merge-to-p2')), findsNothing); // "Player 02"
    expect(find.byKey(_k('merge-to-p23')), findsNothing);
    await tester.enterText(find.byKey(_k('merge-search')), 'ghost');
    await tester.pumpAndSettle();
    expect(find.byKey(_k('merge-to-ghost')), findsNothing);
    expect(
        find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text('No players match')),
        findsOneWidget);
  });

  testWidgets('merge cancel does nothing', (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    await _openSheet(tester, 'ann');
    await _tapInSheet(tester, 'merge-player');
    await _tapInSheet(tester, 'merge-to-al');
    await confirmDialog(tester, 'Cancel');
    expect(env.calls, isNot(contains('POST /aliases')));
  });

  testWidgets('anonymise confirms and posts mode', (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    await _openSheet(tester, 'ann');
    await _tapInSheet(tester, 'anonymise-player');
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Anonymise Ann?'), findsOneWidget);
    expect(env.calls, isNot(contains('POST /players/ann/hide')));
    await confirmDialog(tester, 'Anonymise');
    final r = env.requests.firstWhere((r) => r.url.path.endsWith('/hide'));
    expect(r.url.path, endsWith('/players/ann/hide'));
    expect(jsonDecode(r.body), <String, Object?>{'mode': 'anonymise'});
  });

  testWidgets('remove confirms and posts mode; cancel does nothing',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    await _openSheet(tester, 'ann');
    await _tapInSheet(tester, 'remove-player');
    expect(find.text('Remove Ann?'), findsOneWidget);
    await confirmDialog(tester, 'Cancel');
    expect(env.calls, isNot(contains('POST /players/ann/hide')));

    await _openSheet(tester, 'ann');
    await _tapInSheet(tester, 'remove-player');
    await confirmDialog(tester, 'Remove');
    final r = env.requests.firstWhere((r) => r.url.path.endsWith('/hide'));
    expect(jsonDecode(r.body), <String, Object?>{'mode': 'remove'});
  });

  testWidgets('removing a player who was just hidden elsewhere is safe',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    await _openSheet(tester, 'ann');
    env.ahHidden = true; // the server now reports Ann as hidden
    await _tapInSheet(tester, 'remove-player');
    await confirmDialog(tester, 'Remove');
    expect(tester.takeException(), isNull);
    expect(find.byKey(_k('player-ann')), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(_k('hidden-ann')), matching: find.text('Removed')),
        findsOneWidget);
    expect(
        tester
            .getRect(find.descendant(
                of: find.byKey(_k('hidden-ann')),
                matching: find.text('Removed')))
            .left,
        greaterThan(tester
            .getRect(find.descendant(
                of: find.byKey(_k('hidden-ann')), matching: find.text('Ann')))
            .right));
    expect(find.byKey(_k('unhide-ann')), findsOneWidget);
  });

  testWidgets('action failure and offline show a toast', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.failing['POST /players/ann/hide'] = 500;
    await pumpOwner(tester, const OwnerPlayersScreen(), env: env);
    await _openSheet(tester, 'ann');
    await _tapInSheet(tester, 'anonymise-player');
    await confirmDialog(tester, 'Anonymise');
    expect(find.text(groupFailText), findsOneWidget);
    expect(find.byKey(_k('player-ann')), findsOneWidget);

    env.failing.clear();
    env.throwing.add('POST /aliases');
    ScaffoldMessenger.of(tester.element(find.byType(OwnerPlayersScreen)))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await _openSheet(tester, 'ann');
    await _tapInSheet(tester, 'merge-player');
    await _tapInSheet(tester, 'merge-to-al');
    await confirmDialog(tester, 'Merge');
    expect(find.text(groupFailText), findsOneWidget);
  });

  testWidgets('hidden list: tag and Show again calls unhide', (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    expect(find.text('Hidden players'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(_k('hidden-zed')), matching: find.text('Removed')),
        findsOneWidget);
    final Rect name = tester.getRect(find.descendant(
        of: find.byKey(_k('hidden-zed')), matching: find.text('Zed')));
    final Rect tag = tester.getRect(find.descendant(
        of: find.byKey(_k('hidden-zed')), matching: find.text('Removed')));
    expect(tag.left, greaterThan(name.right));
    expect((tag.center.dy - name.center.dy).abs(), lessThan(4));
    await tester.tap(find.byKey(_k('unhide-zed')));
    await tester.pumpAndSettle();
    expect(env.calls, contains('DELETE /players/zed/hide'));
  });

  testWidgets('merged names show display name; Undo deletes alias',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerPlayersScreen());
    expect(find.text('Merged names'), findsOneWidget);
    expect(find.text('bo → Ann'), findsOneWidget);
    expect(find.text('Hidden players stay hidden after merges are undone.'),
        findsOneWidget);
    await tester.tap(find.byKey(_k('undo-bo')));
    await tester.pumpAndSettle();
    expect(env.calls, contains('DELETE /aliases/bo'));
  });

  testWidgets('Show again failure shows a toast', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.failing['DELETE /players/zed/hide'] = 500;
    await pumpOwner(tester, const OwnerPlayersScreen(), env: env);
    await tester.tap(find.byKey(_k('unhide-zed')));
    await tester.pumpAndSettle();
    expect(find.text(groupFailText), findsOneWidget);
  });

  testWidgets('sheets are at most 70% of the screen height', (tester) async {
    final env = await _manyEnv();
    await pumpOwner(tester, const OwnerPlayersScreen(), env: env);
    tester.view.physicalSize = const Size(400, 700);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_k('player-search')), 'player 23');
    await tester.pumpAndSettle();
    await _openSheet(tester, 'p23');
    expect(tester.getSize(find.byType(BottomSheet)).height,
        lessThanOrEqualTo(700 * 0.7));
    await _tapInSheet(tester, 'merge-player');
    await tester.enterText(find.byKey(_k('merge-search')), 'player');
    await tester.pumpAndSettle();
    expect(find.byKey(_k('merge-to-p1')), findsOneWidget);
    expect(tester.getSize(find.byType(BottomSheet)).height,
        lessThanOrEqualTo(700 * 0.7));
    expect(tester.takeException(), isNull);
  });

  testWidgets('load failure shows a banner with retry', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.failing['GET /players'] = 500;
    await pumpOwner(tester, const OwnerPlayersScreen(), env: env);
    expect(find.byKey(_k('retry-load')), findsOneWidget);
    env.failing.clear();
    await tester.tap(find.byKey(_k('retry-load')));
    await tester.pumpAndSettle();
    expect(find.byKey(_k('retry-load')), findsNothing);
    expect(find.byKey(_k('player-ann')), findsOneWidget);
  });
}
