import 'package:colorup/screens/owner/owner_games_screen.dart';
import 'package:colorup/screens/owner/owner_removed_games_screen.dart';
import 'package:colorup/theme/app_palette.dart';
import 'package:colorup/widgets/group_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '_group_test_env.dart';

ValueKey<String> _k(String s) => ValueKey<String>(s);

/// Three games over two months, listed oldest first as the server does.
/// 2026-11-15 is a Sunday, 2026-12-01 a Tuesday, 2026-12-05 a Saturday.
List<Map<String, Object?>> threeGames() => <Map<String, Object?>>[
      statsGame('g3', '2026-11-15', <(String, int, int)>[
        ('Ann', 1000, 1),
        ('Bo', -1000, 1),
      ]),
      statsGame('g1', '2026-12-01', <(String, int, int)>[
        ('Ann', 6400, 1),
        ('Bo', -4200, 2),
        ('Cy', -2200, 1),
      ]),
      statsGame('g2', '2026-12-05', <(String, int, int)>[
        ('Ann', 500, 1),
        ('Bo', 0, 1),
        ('Cy', -500, 1),
        ('Dee', 0, 1),
      ]),
    ];

Future<GroupTestEnv> envWith({
  List<Map<String, Object?>>? games,
  List<Map<String, Object?>>? removed,
  String? currency = 'dollar',
}) async {
  final env = await groupTestEnv(owner: true);
  env.statsGames = games;
  env.removed = removed;
  env.currency = currency;
  return env;
}

Finder inRow(String id, String text) =>
    find.descendant(of: find.byKey(_k('game-$id')), matching: find.text(text));

AppPalette palette(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(OwnerGamesScreen)))
        .extension<AppPalette>()!;

Future<void> openGame(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(_k('game-$id')));
  await tester.pumpAndSettle();
}

void main() {
  Finder removePill(String id) => find.byKey(_k('remove-$id'));

  testWidgets(
      'season chips; the current season is selected; picking one '
      'loads its games', (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    final chips = find.byType(ChoiceChip);
    expect(chips, findsNWidgets(2));
    expect(
        tester.widget<ChoiceChip>(find.byKey(_k('season-chip-2026'))).selected,
        isTrue);
    await tester.tap(find.byKey(_k('season-chip-m3')));
    await tester.pumpAndSettle();
    expect(
        env.requests.any((r) =>
            r.url.path.endsWith('/stats') &&
            r.url.queryParameters['season'] == 'm3'),
        isTrue);
  });

  testWidgets('games are grouped by month, newest first', (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(games: threeGames()));
    final double dec = tester.getTopLeft(find.text('December 2026')).dy;
    final double nov = tester.getTopLeft(find.text('November 2026')).dy;
    final double g1 = tester.getTopLeft(find.byKey(_k('game-g1'))).dy;
    final double g2 = tester.getTopLeft(find.byKey(_k('game-g2'))).dy;
    final double g3 = tester.getTopLeft(find.byKey(_k('game-g3'))).dy;
    expect(dec < g2 && g2 < g1 && g1 < nov && nov < g3, isTrue);
    expect(
        find.ancestor(
            of: find.text('December 2026'),
            matching: find.byType(SectionLabel)),
        findsOneWidget);
  });

  testWidgets('each game row reads as one button for screen readers',
      (tester) async {
    final SemanticsHandle h = tester.ensureSemantics();
    await pumpOwner(tester, const OwnerGamesScreen());
    expect(
        tester.getSemantics(find.byKey(const ValueKey<String>('game-g1'))),
        containsSemantics(
          label: 'Tuesday, December 1. 3 players · 4 buy-ins. '
              'Ann +\$64.00. Bo -\$42.00',
          isButton: true,
          hasTapAction: true,
        ));
    h.dispose();
  });

  testWidgets('anonymised players read Player N in the app language',
      (tester) async {
    final List<Map<String, Object?>> games = <Map<String, Object?>>[
      <String, Object?>{
        'id': 'a1',
        'date': '2026-12-01',
        'players': <Object?>[
          <String, Object?>{
            'key': 'anon:1',
            'name': 'Player 1',
            'netCents': 500,
            'buyIns': 1
          },
          <String, Object?>{
            'key': 'bo',
            'name': 'Bo',
            'netCents': -500,
            'buyIns': 1
          },
        ],
      },
    ];
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(games: games), locale: const Locale('zh'));
    expect(find.textContaining('玩家 1'), findsWidgets);
    expect(find.textContaining('Player 1'), findsNothing);
  });

  testWidgets('month labels and weekdays follow the app locale (zh)',
      (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(games: threeGames()), locale: const Locale('zh'));
    expect(find.text('2026年12月'), findsOneWidget);
    expect(find.text('2026年11月'), findsOneWidget);
    expect(inRow('g2', '周六'), findsOneWidget);
    expect(inRow('g1', '3 人 · 4 次买入'), findsOneWidget);
  });

  testWidgets('a game row shows the date block, counts, winner and loser',
      (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(games: threeGames()));
    final AppPalette p = palette(tester);
    expect(inRow('g1', '01'), findsOneWidget);
    expect(inRow('g1', 'Tue'), findsOneWidget);
    expect(inRow('g1', '3 players · 4 buy-ins'), findsOneWidget);
    expect(
        tester.widget<Text>(inRow('g1', '▲ Ann +\$64.00')).style?.color, p.win);
    expect(
        tester.widget<Text>(inRow('g1', '▼ Bo -\$42.00')).style?.color, p.loss);
    expect(inRow('g2', 'Sat'), findsOneWidget);
    expect(inRow('g2', '4 players · 4 buy-ins'), findsOneWidget);
    expect(inRow('g3', '2 players · 2 buy-ins'), findsOneWidget);
  });

  testWidgets('a side with nobody is left out; ties go to the first name',
      (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(games: <Map<String, Object?>>[
          statsGame('e', '2026-12-02', <(String, int, int)>[
            ('Zed', 0, 1),
            ('Al', 0, 1),
          ]),
          statsGame('t', '2026-12-03', <(String, int, int)>[
            ('Zed', 300, 1),
            ('Bea', 300, 1),
            ('Yan', -300, 1),
            ('Cat', -300, 1),
          ]),
        ]));
    expect(
        find.descendant(
            of: find.byKey(_k('game-e')),
            matching: find.textContaining(RegExp('[▲▼]'))),
        findsNothing);
    expect(inRow('t', '▲ Bea +\$3.00'), findsOneWidget);
    expect(inRow('t', '▼ Cat -\$3.00'), findsOneWidget);
  });

  testWidgets('summary: games, money changed hands, players a night',
      (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(games: threeGames()));
    Finder tile(String key, String text) =>
        find.descendant(of: find.byKey(_k(key)), matching: find.text(text));
    expect(tile('stat-games', '3'), findsOneWidget);
    expect(tile('stat-games', 'games'), findsOneWidget);
    // 10 + 64 + 5 dollars won.
    expect(tile('stat-moved', '\$79.00'), findsOneWidget);
    expect(tile('stat-moved', 'changed hands'), findsOneWidget);
    // (2 + 3 + 4) / 3 = 3.
    expect(tile('stat-avg', '3'), findsOneWidget);
    expect(tile('stat-avg', 'players a night'), findsOneWidget);
  });

  testWidgets('summary: a fractional average keeps one decimal',
      (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(games: <Map<String, Object?>>[
          ...threeGames().take(2),
          statsGame('g4', '2026-12-09', <(String, int, int)>[
            ('Ann', 100, 1),
            ('Bo', -100, 1),
          ]),
        ]));
    // (2 + 3 + 2) / 3 = 2.33 -> 2.3
    expect(
        find.descendant(
            of: find.byKey(_k('stat-avg')), matching: find.text('2.3')),
        findsOneWidget);
  });

  testWidgets('summary says "game" for a single game', (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen());
    expect(
        find.descendant(
            of: find.byKey(_k('stat-games')), matching: find.text('game')),
        findsOneWidget);
  });

  testWidgets('a season without games hides the summary', (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(games: <Map<String, Object?>>[]));
    expect(find.byKey(_k('stat-games')), findsNothing);
    expect(find.text('No games in this season.'), findsOneWidget);
  });

  testWidgets('currency comes from the group; unknown or missing is dollar',
      (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(currency: 'yuan'));
    expect(inRow('g1', '▲ Ann +¥64.00'), findsOneWidget);
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(currency: 'peso'));
    expect(inRow('g1', '▲ Ann +\$64.00'), findsOneWidget);
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(currency: null));
    expect(inRow('g1', '▲ Ann +\$64.00'), findsOneWidget);
  });

  testWidgets('tapping a game opens its sheet with every player, best first',
      (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen());
    await openGame(tester, 'g1');
    final Finder sheet = find.byType(BottomSheet);
    Finder inSheet(String s) =>
        find.descendant(of: sheet, matching: find.text(s));
    expect(inSheet('Tuesday, December 1'), findsOneWidget);
    expect(inSheet('3 players · 4 buy-ins · \$64.00 changed hands'),
        findsOneWidget);
    final double ann = tester.getTopLeft(inSheet('Ann')).dy;
    final double cy = tester.getTopLeft(inSheet('Cy')).dy;
    final double bo = tester.getTopLeft(inSheet('Bo')).dy;
    expect(ann < cy && cy < bo, isTrue);
    final AppPalette p = palette(tester);
    expect(tester.widget<Text>(inSheet('+\$64.00')).style?.color, p.win);
    expect(tester.widget<Text>(inSheet('-\$42.00')).style?.color, p.loss);
    expect(tester.widget<PillButton>(removePill('g1')).kind, PillKind.danger);
    expect(inSheet('Remove from scoreboard'), findsOneWidget);
  });

  testWidgets('sheet amounts line up on the right edge, whatever the name',
      (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen());
    await openGame(tester, 'g1');
    final Finder sheet = find.byType(BottomSheet);
    final List<double> rights = <double>[
      for (final String s in <String>['+\$64.00', '-\$42.00'])
        tester
            .getTopRight(find.descendant(of: sheet, matching: find.text(s)))
            .dx,
    ];
    expect(rights[0], moreOrLessEquals(rights[1], epsilon: 0.5));
    // Pinned near the sheet's right edge, not floating mid-row.
    expect(rights[0], greaterThan(tester.getTopRight(sheet).dx - 40));
  });

  testWidgets('sheet Remove closes it, confirms, then removes', (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    await openGame(tester, 'g1');
    await tester.tap(removePill('g1'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(env.calls, isNot(contains('DELETE /games/g1')));
    await confirmDialog(tester, 'Remove');
    expect(env.calls, contains('DELETE /games/g1'));
  });

  testWidgets('remove cancelled calls nothing', (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    await openGame(tester, 'g1');
    await tester.tap(removePill('g1'));
    await tester.pumpAndSettle();
    await confirmDialog(tester, 'Cancel');
    expect(env.calls, isNot(contains('DELETE /games/g1')));
  });

  testWidgets('action that throws shows a message', (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    env.throwing.add('DELETE /games/g1');
    await openGame(tester, 'g1');
    await tester.tap(removePill('g1'));
    await tester.pumpAndSettle();
    await confirmDialog(tester, 'Remove');
    expect(find.text(groupFailText), findsOneWidget);
  });

  testWidgets('removed games: one row with the count, no inline list',
      (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen());
    final Finder row = find.byKey(_k('removed-games'));
    expect(tester.widget<NavRow>(row).trailingText, '1');
    expect(find.descendant(of: row, matching: find.text('Removed games')),
        findsOneWidget);
    expect(
        find.descendant(
            of: row,
            matching:
                find.text('Hidden from the scoreboard; you can restore them')),
        findsOneWidget);
    expect(find.text('Removed'), findsOneWidget);
    expect(find.byKey(_k('restore-r1')), findsNothing);
  });

  testWidgets('no removed games hides the removed row', (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen(),
        env: await envWith(removed: <Map<String, Object?>>[]));
    expect(find.byKey(_k('removed-games')), findsNothing);
    expect(find.text('Removed'), findsNothing);
  });

  testWidgets('the removed row opens the page; coming back reloads',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    await tester.tap(find.byKey(_k('removed-games')));
    await tester.pumpAndSettle();
    expect(find.byType(OwnerRemovedGamesScreen), findsOneWidget);
    await tester.tap(find.byKey(_k('restore-r1')));
    await tester.pumpAndSettle();
    expect(env.calls, contains('POST /games/r1/restore'));
    env.removed = <Map<String, Object?>>[];
    env.requests.clear();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(env.calls, contains('GET /stats'));
    expect(find.byKey(_k('removed-games')), findsNothing);
  });

  testWidgets('load failure shows a banner with retry', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.throwing.add('GET /removed');
    await pumpOwner(tester, const OwnerGamesScreen(), env: env);
    expect(find.text("Couldn't load some group data. Check your connection."),
        findsOneWidget);
    env.throwing.clear();
    await tester.tap(find.byKey(_k('retry-load')));
    await tester.pumpAndSettle();
    expect(find.byKey(_k('retry-load')), findsNothing);
    expect(find.byKey(_k('removed-games')), findsOneWidget);
  });

  testWidgets('Retry after a failed season pick requests that season',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    env.throwing.add('GET /stats');
    await tester.tap(find.byKey(_k('season-chip-m3')));
    await tester.pumpAndSettle();
    expect(find.byKey(_k('retry-load')), findsOneWidget);
    env.throwing.clear();
    env.requests.clear();
    await tester.tap(find.byKey(_k('retry-load')));
    await tester.pumpAndSettle();
    final stats = env.requests.where((r) => r.url.path.endsWith('/stats'));
    expect(stats.single.url.queryParameters['season'], 'm3');
  });
}
