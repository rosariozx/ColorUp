import 'package:colorup/screens/group_owner_tools_screen.dart';
import 'package:colorup/screens/group_screen.dart';
import 'package:colorup/screens/scoreboard_screen.dart';
import 'package:colorup/services/group_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../services/_group_fixtures.dart';
import '_group_test_env.dart';

void main() {
  group('status line', () {
    testWidgets('all sent when nothing is eligible', (tester) async {
      final env = await groupTestEnv();
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text('All games sent'), findsOneWidget);
      expect(find.text('Arrowfest'), findsOneWidget);
    });

    testWidgets('waiting to send', (tester) async {
      final env = await groupTestEnv();
      env.store.rooms['a'] = game('a');
      env.store.rooms['b'] = game('b');
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text('2 waiting to send'), findsOneWidget);
    });

    testWidgets('hosted on another phone', (tester) async {
      final env = await groupTestEnv();
      env.store.rooms['a'] = game('a');
      await env.settings.setStates(
          <String, GameState>{'a': const GameState('hostedElsewhere', 0)});
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text('1 hosted on another phone'), findsOneWidget);
    });

    testWidgets('invalid games are counted instead of "all sent"',
        (tester) async {
      final env = await groupTestEnv();
      env.store.rooms['a'] = game('a');
      env.store.rooms['b'] = game('b');
      await env.settings.setStates(<String, GameState>{
        'a': const GameState('invalid', 0),
        'b': const GameState('invalid', 0),
      });
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text("2 games couldn't be added"), findsOneWidget);
      expect(find.text('All games sent'), findsNothing);
    });

    testWidgets('one invalid game, singular; zh', (tester) async {
      final env = await groupTestEnv();
      env.store.rooms['a'] = game('a');
      await env.settings
          .setStates(<String, GameState>{'a': const GameState('invalid', 0)});
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text("1 game couldn't be added"), findsOneWidget);
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}),
          locale: const Locale('zh'));
      expect(find.text('1 局无法加入群组'), findsOneWidget);
    });

    testWidgets('rejected', (tester) async {
      final env = await groupTestEnv();
      await env.settings.setRejected(true);
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      expect(
          find.text("Couldn't upload: check the group link"), findsOneWidget);
    });

    testWidgets('zh', (tester) async {
      final env = await groupTestEnv();
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}),
          locale: const Locale('zh'));
      expect(find.text('所有对局已发送'), findsOneWidget);
    });
  });

  group('links', () {
    testWidgets(
        'View opens the in-app viewer on the public url; Share shares it',
        (tester) async {
      final env = await groupTestEnv();
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      await tester.tap(find.byKey(const ValueKey<String>('share-scoreboard')));
      await tester.pumpAndSettle();
      expect(env.shared.single, 'https://x.test/s/s?lang=en');
      await tester.tap(find.text('View scoreboard'));
      await tester.pumpAndSettle();
      final ScoreboardScreen s =
          tester.widget<ScoreboardScreen>(find.byType(ScoreboardScreen));
      expect(s.title, 'Arrowfest');
      expect(s.shareUrl, 'https://x.test/s/s?lang=en');
      expect(env.views.last.loads.single.toString(),
          'https://x.test/s/s?lang=en&app=1');
      expect(env.launched, isEmpty);
    });

    testWidgets('zh locale gives lang=zh', (tester) async {
      final env = await groupTestEnv();
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}),
          locale: const Locale('zh'));
      await tester.tap(find.text('查看记分板'));
      await tester.pumpAndSettle();
      expect(env.views.last.loads.single.toString(),
          'https://x.test/s/s?lang=zh&app=1');
      expect(env.launched, isEmpty);
    });

    testWidgets('member has no owner items and calls nothing', (tester) async {
      final env = await groupTestEnv();
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text('All-time'), findsNothing);
      expect(find.text('Owner tools'), findsNothing);
      expect(env.requests, isEmpty);
    });

    testWidgets('owner All-time opens the viewer on the owner-view url',
        (tester) async {
      final env = await groupTestEnv(owner: true);
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text('Owner tools'), findsOneWidget);
      await tester.tap(find.text('All-time'));
      await tester.pumpAndSettle();
      expect(env.calls, contains('POST /owner-view'));
      final ScoreboardScreen s =
          tester.widget<ScoreboardScreen>(find.byType(ScoreboardScreen));
      expect(s.title, 'All-time');
      expect(s.shareUrl, 'https://x.test/s/s?lang=en');
      final Uri u = env.views.last.loads.single;
      expect(u.path, '/s/s/all');
      expect(u.queryParameters,
          <String, String>{'t': 'abc', 'app': '1', 'lang': 'en'});
      expect(env.launched, isEmpty);
    });

    testWidgets('owner-view failure shows the viewer error state',
        (tester) async {
      final env = await groupTestEnv(owner: true);
      env.failing['POST /owner-view'] = 500;
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      await tester.tap(find.text('All-time'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load the scoreboard"), findsOneWidget);
      expect(find.text('Check your internet connection.'), findsOneWidget);
      expect(env.views.last.loads, isEmpty);
      env.failing.clear();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(env.calls.where((c) => c == 'POST /owner-view').length, 2);
      expect(env.views.last.loads.single.path, '/s/s/all');
    });

    testWidgets('owner-view rejected says the all-time view can\'t open',
        (tester) async {
      final env = await groupTestEnv(owner: true);
      env.failing['POST /owner-view'] = 403;
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      await tester.tap(find.text('All-time'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load the scoreboard"), findsOneWidget);
      expect(find.text("Couldn't open the all-time view. Try again later."),
          findsOneWidget);
      expect(find.text('Check your internet connection.'), findsNothing);
      expect(env.views.last.loads, isEmpty);
    });

    testWidgets('owner-view rejected, zh', (tester) async {
      final env = await groupTestEnv(owner: true);
      env.failing['POST /owner-view'] = 403;
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}),
          locale: const Locale('zh'));
      await tester.tap(find.text('历史总榜').first);
      await tester.pumpAndSettle();
      expect(find.text('无法打开历史总榜，请稍后再试。'), findsOneWidget);
    });

    testWidgets('Open in browser failure in the viewer shows a message',
        (tester) async {
      final env = await groupTestEnv();
      env.launchOk = false;
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      await tester.tap(find.text('View scoreboard'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('viewer-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open in browser'));
      await tester.pumpAndSettle();
      expect(env.launched.single.toString(), 'https://x.test/s/s?lang=en');
      expect(
          find.text("That didn't work. Check your connection and try again."),
          findsOneWidget);
    });

    testWidgets('Owner tools row opens owner tools', (tester) async {
      final env = await groupTestEnv(owner: true);
      await pumpGroup(tester, env, GroupScreen(onLeft: () {}));
      await tester.tap(find.text('Owner tools'));
      await tester.pumpAndSettle();
      expect(find.byType(GroupOwnerToolsScreen), findsOneWidget);
    });

    testWidgets('leave needs confirmation', (tester) async {
      final env = await groupTestEnv();
      bool left = false;
      await pumpGroup(tester, env, GroupScreen(onLeft: () => left = true));
      await tester.ensureVisible(find.text('Leave group'));
      await tester.tap(find.text('Leave group'));
      await tester.pumpAndSettle();
      expect(env.settings.isJoined, isTrue);
      await confirmDialog(tester, 'Leave group');
      expect(env.settings.isJoined, isFalse);
      expect(left, isTrue);
    });
  });
}
