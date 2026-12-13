import 'dart:async';

import 'package:colorup/screens/owner/owner_games_screen.dart';
import 'package:colorup/widgets/group_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '_group_test_env.dart';

void main() {
  Finder removePill(String id) => find.byKey(ValueKey<String>('remove-$id'));

  testWidgets(
      'season chips; the current season is selected; picking one '
      'loads its games', (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    final chips = find.byType(ChoiceChip);
    expect(chips, findsNWidgets(2));
    expect(
        tester
            .widget<ChoiceChip>(
                find.byKey(const ValueKey<String>('season-chip-2026')))
            .selected,
        isTrue);
    await tester.tap(find.byKey(const ValueKey<String>('season-chip-m3')));
    await tester.pumpAndSettle();
    expect(
        env.requests.any((r) =>
            r.url.path.endsWith('/stats') &&
            r.url.queryParameters['season'] == 'm3'),
        isTrue);
  });

  testWidgets('game rows show date and players', (tester) async {
    await pumpOwner(tester, const OwnerGamesScreen());
    expect(find.byKey(const ValueKey<String>('game-g1')), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey<String>('game-g1')),
            matching: find.text('2026-12-01')),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey<String>('game-g1')),
            matching: find.text('Ann')),
        findsOneWidget);
  });

  testWidgets('remove a game confirms; restore a removed game', (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    expect(tester.widget<PillButton>(removePill('g1')).kind, PillKind.danger);
    await tester.tap(removePill('g1'));
    await tester.pumpAndSettle();
    expect(env.calls, isNot(contains('DELETE /games/g1')));
    await confirmDialog(tester, 'Remove');
    expect(env.calls, contains('DELETE /games/g1'));
    expect(find.text('Restores the last version uploaded before removal.'),
        findsOneWidget);
    expect(
        tester
            .widget<PillButton>(
                find.byKey(const ValueKey<String>('restore-r1')))
            .kind,
        PillKind.tinted);
    await tester.tap(find.byKey(const ValueKey<String>('restore-r1')));
    await tester.pumpAndSettle();
    expect(env.calls, contains('POST /games/r1/restore'));
  });

  testWidgets('remove cancelled calls nothing', (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    await tester.tap(removePill('g1'));
    await tester.pumpAndSettle();
    await confirmDialog(tester, 'Cancel');
    expect(env.calls, isNot(contains('DELETE /games/g1')));
  });

  testWidgets('action that throws shows a message', (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    env.throwing.add('DELETE /games/g1');
    await tester.tap(removePill('g1'));
    await tester.pumpAndSettle();
    await confirmDialog(tester, 'Remove');
    expect(find.text(groupFailText), findsOneWidget);
  });

  testWidgets('load failure shows a banner with retry', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.throwing.add('GET /removed');
    await pumpOwner(tester, const OwnerGamesScreen(), env: env);
    expect(find.text("Couldn't load some group data. Check your connection."),
        findsOneWidget);
    env.throwing.clear();
    await tester.tap(find.byKey(const ValueKey<String>('retry-load')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('retry-load')), findsNothing);
    expect(find.byKey(const ValueKey<String>('restore-r1')), findsOneWidget);
  });

  testWidgets('Retry after a failed season pick requests that season',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    env.throwing.add('GET /stats');
    await tester.tap(find.byKey(const ValueKey<String>('season-chip-m3')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('retry-load')), findsOneWidget);
    env.throwing.clear();
    env.requests.clear();
    await tester.tap(find.byKey(const ValueKey<String>('retry-load')));
    await tester.pumpAndSettle();
    final stats = env.requests.where((r) => r.url.path.endsWith('/stats'));
    expect(stats.single.url.queryParameters['season'], 'm3');
  });

  testWidgets('Restore ignores taps while the request is in flight',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerGamesScreen());
    final hold = env.holds['POST /games/r1/restore'] = Completer<void>();
    await tester.tap(find.byKey(const ValueKey<String>('restore-r1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('restore-r1')));
    await tester.pump();
    hold.complete();
    await tester.pumpAndSettle();
    expect(env.calls.where((c) => c == 'POST /games/r1/restore').length, 1);
  });
}
