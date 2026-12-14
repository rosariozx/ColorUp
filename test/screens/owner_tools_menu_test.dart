import 'dart:convert';

import 'package:colorup/screens/group_owner_tools_screen.dart';
import 'package:colorup/screens/owner/owner_games_screen.dart';
import 'package:colorup/screens/owner/owner_players_screen.dart';
import 'package:colorup/screens/owner/owner_rebind_screen.dart';
import 'package:colorup/screens/owner/owner_seasons_screen.dart';
import 'package:colorup/services/group_settings.dart';
import 'package:colorup/widgets/group_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../services/_group_fixtures.dart';
import '_group_test_env.dart';

void main() {
  String? count(WidgetTester tester, String title) =>
      tester.widget<NavRow>(find.widgetWithText(NavRow, title)).trailingText;

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  testWidgets('menu shows the three groups and four rows with counts',
      (tester) async {
    final env = await groupTestEnv(owner: true);
    env.store.rooms['h1'] = game('h1');
    await env.settings.setStates(
        <String, GameState>{'h1': const GameState('hostedElsewhere', 0)});
    await pumpOwner(tester, const GroupOwnerToolsScreen(), env: env);
    expect(find.text('Scoreboard'), findsOneWidget);
    expect(find.text('Manage'), findsOneWidget);
    expect(find.text('Join link'), findsOneWidget);
    expect(find.byType(NavRow), findsNWidgets(4));
    expect(count(tester, 'Seasons'), '1'); // manual seasons only
    expect(count(tester, 'Players'), '2'); // hidden Zed not counted
    expect(count(tester, 'Games'), '1'); // games in the current season
    // ...and the row says which season the count is for.
    expect(find.text('2026 season'), findsOneWidget);
    expect(count(tester, 'Games from another phone'), '1');
  });

  testWidgets('public switch calls PUT /settings', (tester) async {
    final env = await pumpOwner(tester, const GroupOwnerToolsScreen());
    await tester.tap(find.byKey(const ValueKey<String>('public-switch')));
    await tester.pumpAndSettle();
    final r = env.requests.firstWhere((r) => r.method == 'PUT');
    expect(r.url.path, '/api/g/s/settings');
    expect(jsonDecode(r.body), <String, Object?>{'public': false});
    expect(r.headers['Authorization'], 'Bearer SECRETKEY');
    expect(find.text('SECRETKEY'), findsNothing);
  });

  testWidgets('public switch answered with 500 shows a message and reverts',
      (tester) async {
    final env = await groupTestEnv(owner: true);
    env.failing['PUT /settings'] = 500;
    await pumpOwner(tester, const GroupOwnerToolsScreen(), env: env);
    await tester.tap(find.byKey(const ValueKey<String>('public-switch')));
    await tester.pumpAndSettle();
    expect(find.text(groupFailText), findsOneWidget);
    expect(
        tester
            .widget<Switch>(find.byKey(const ValueKey<String>('public-switch')))
            .value,
        isTrue);
  });

  testWidgets('initial load failures show a banner with retry', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.failing['GET /players'] = 500;
    env.throwing.add('GET /stats');
    await pumpOwner(tester, const GroupOwnerToolsScreen(), env: env);
    expect(find.text("Couldn't load some group data. Check your connection."),
        findsOneWidget);
    Switch publicSwitch() => tester
        .widget<Switch>(find.byKey(const ValueKey<String>('public-switch')));
    expect(publicSwitch().onChanged, isNull); // state unknown: no toggling
    env.failing.clear();
    env.throwing.clear();
    await tester.tap(find.byKey(const ValueKey<String>('retry-load')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('retry-load')), findsNothing);
    expect(count(tester, 'Players'), '2');
    expect(publicSwitch().onChanged, isNotNull);
  });

  testWidgets('rows open their pages', (tester) async {
    await pumpOwner(tester, const GroupOwnerToolsScreen());
    for (final (String title, Type page) in <(String, Type)>[
      ('Seasons', OwnerSeasonsScreen),
      ('Players', OwnerPlayersScreen),
      ('Games', OwnerGamesScreen),
      ('Games from another phone', OwnerRebindScreen),
    ]) {
      await tester.tap(find.widgetWithText(NavRow, title));
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget, reason: title);
      await back(tester);
    }
  });

  testWidgets('counts refresh after returning from a page', (tester) async {
    final env = await pumpOwner(tester, const GroupOwnerToolsScreen());
    expect(count(tester, 'Players'), '2');
    await tester.tap(find.widgetWithText(NavRow, 'Players'));
    await tester.pumpAndSettle();
    env.ahHidden = true; // e.g. Ann was removed on the Players page
    await back(tester);
    expect(count(tester, 'Players'), '1');
  });

  testWidgets('reset join link confirms and shows the new link',
      (tester) async {
    final env = await pumpOwner(tester, const GroupOwnerToolsScreen());
    expect(find.text('Reset join link'), findsOneWidget);
    expect(
        tester
            .widget<PillButton>(find.widgetWithText(PillButton, 'Reset'))
            .kind,
        PillKind.danger);
    await tester.tap(find.widgetWithText(PillButton, 'Reset'));
    await tester.pumpAndSettle();
    expect(find.text('Reset the join link?'), findsOneWidget);
    expect(env.calls, isNot(contains('POST /group-key')));
    await confirmDialog(tester, 'Reset link');
    expect(find.byKey(const ValueKey<String>('new-join-link')), findsOneWidget);
    expect(find.text('https://x.test/j/s#NEWKEY'), findsOneWidget);
    final List<Object?> clipboard = <Object?>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard.add(call.arguments);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.tap(find.widgetWithText(PillButton, 'Copy').last);
    await tester.pumpAndSettle();
    expect(clipboard, <Object?>[
      <String, Object?>{'text': 'https://x.test/j/s#NEWKEY'}
    ]);
    expect(find.text('Copied'), findsOneWidget);
    await tester.tap(find.widgetWithText(PillButton, 'Share').last);
    await tester.pumpAndSettle();
    expect(env.shared.single, 'https://x.test/j/s#NEWKEY');
    expect(env.settings.link!.key, 'SECRETKEY');
    expect(env.settings.link!.isOwner, isTrue);
  });

  testWidgets('reset join link cancelled does nothing', (tester) async {
    final env = await pumpOwner(tester, const GroupOwnerToolsScreen());
    await tester.tap(find.widgetWithText(PillButton, 'Reset'));
    await tester.pumpAndSettle();
    await confirmDialog(tester, 'Cancel');
    expect(env.calls, isNot(contains('POST /group-key')));
    expect(find.byKey(const ValueKey<String>('new-join-link')), findsNothing);
  });

  testWidgets('reset join link failure shows a message', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.failing['POST /group-key'] = 500;
    await pumpOwner(tester, const GroupOwnerToolsScreen(), env: env);
    await tester.tap(find.widgetWithText(PillButton, 'Reset'));
    await tester.pumpAndSettle();
    await confirmDialog(tester, 'Reset link');
    expect(find.text(groupFailText), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('new-join-link')), findsNothing);
  });

  group('invite links', () {
    late List<String> copied;
    void mockClipboard(WidgetTester tester) {
      copied = <String>[];
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
    }

    Future<void> tapPill(WidgetTester tester, String key) async {
      final Finder f = find.byKey(ValueKey<String>(key));
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('Copy on the join link puts the current link on the clipboard',
        (tester) async {
      mockClipboard(tester);
      final env = await pumpOwner(tester, const GroupOwnerToolsScreen());
      expect(find.text('Invite links'), findsOneWidget);
      expect(find.text('Anyone with it can join the group and add games.'),
          findsOneWidget);
      await tapPill(tester, 'copy-join');
      expect(env.calls, contains('GET /join-link'));
      expect(copied, <String>['https://x.test/j/s#JOINKEY']);
      expect(
          find.text("Join link copied. Paste it to whoever you're inviting."),
          findsOneWidget);
      expect(env.shared, isEmpty);
    });

    testWidgets("owner link: warns first, then copies this phone's owner link",
        (tester) async {
      mockClipboard(tester);
      final env = await pumpOwner(tester, const GroupOwnerToolsScreen());
      await tapPill(tester, 'copy-owner');
      expect(find.text('Copy the owner link?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(copied, isEmpty);
      await tapPill(tester, 'copy-owner');
      await confirmDialog(tester, 'Copy');
      expect(copied, <String>['https://x.test/o/s#SECRETKEY']);
      expect(find.text('Owner link copied. Keep it private.'), findsOneWidget);
      expect(env.calls, isNot(contains('GET /join-link')));
    });

    testWidgets('join key not on the server yet: paste it once, then copy',
        (tester) async {
      mockClipboard(tester);
      final env = await groupTestEnv(owner: true);
      env.joinStored = false;
      await pumpOwner(tester, const GroupOwnerToolsScreen(), env: env);
      await tapPill(tester, 'copy-join');
      expect(find.text('Paste the current join link'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey<String>('paste-join')),
          'https://x.test/j/s#OLD');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text("That isn't this group's current join link."),
          findsOneWidget);
      expect(copied, isEmpty);
      await tester.enterText(find.byKey(const ValueKey<String>('paste-join')),
          ' https://x.test/j/s#JOINKEY ');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(copied, <String>['https://x.test/j/s#JOINKEY']);
      await tapPill(tester, 'copy-join');
      expect(find.text('Paste the current join link'), findsNothing);
      expect(copied.length, 2);
    });

    testWidgets('offline: a failure note, nothing copied', (tester) async {
      mockClipboard(tester);
      final env = await groupTestEnv(owner: true);
      env.failing['GET /join-link'] = 503;
      await pumpOwner(tester, const GroupOwnerToolsScreen(), env: env);
      await tapPill(tester, 'copy-join');
      expect(copied, isEmpty);
      expect(find.text('Paste the current join link'), findsNothing);
      expect(find.text(groupFailText), findsOneWidget);
    });
  });
}
