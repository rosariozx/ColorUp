import 'dart:convert';

import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/group_owner_tools_screen.dart';
import 'package:colorup/screens/group_screen.dart';
import 'package:colorup/screens/scoreboard_screen.dart';
import 'package:colorup/services/group_link.dart';
import 'package:colorup/services/group_settings.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/_group_fixtures.dart';
import '_fake_scoreboard_web_view.dart';

GroupLink _link(bool owner) => GroupLink(
    base: Uri.parse('https://x.test'),
    slug: 's',
    key: 'SECRETKEY',
    isOwner: owner);

class _Env {
  final SharedPreferences prefs;
  final FakeStore store = FakeStore();
  final List<http.Request> requests = <http.Request>[];
  final List<Uri> launched = <Uri>[];
  final List<String> shared = <String>[];
  final FakeWebViews views = FakeWebViews();
  final Map<String, int> failing = <String, int>{};
  final Set<String> throwing = <String>{};
  bool launchOk = true;
  bool ahHidden = false;
  late final MockClient client;
  _Env(this.prefs) {
    client = MockClient((req) async {
      requests.add(req);
      final String key = '${req.method} ${req.url.path.split('/api/g/s').last}';
      if (throwing.contains(key)) throw http.ClientException('boom');
      if (failing.containsKey(key)) return http.Response('{}', failing[key]!);
      Object body = <String, Object?>{'status': 'ok'};
      switch (key) {
        case 'GET /stats':
          body = <String, Object?>{
            'group': <String, Object?>{
              'name': 'Arrowfest',
              'slug': 's',
              'public': true
            },
            'season': <String, Object?>{'id': '2026', 'name': '2026'},
            'seasons': <Object?>[
              <String, Object?>{'id': '2026', 'name': '2026'},
              <String, Object?>{'id': 'm3', 'name': 'Spring'},
            ],
            'games': <Object?>[
              <String, Object?>{
                'id': 'g1',
                'date': '2026-12-01',
                'players': <Object?>[
                  <String, Object?>{'name': 'Ann'}
                ]
              }
            ],
          };
        case 'GET /players':
          body = <Object?>[
            <String, Object?>{
              'key': 'ann',
              'name': 'Ann',
              'games': 3,
              if (ahHidden) 'hidden': 'remove'
            },
            <String, Object?>{'key': 'al', 'name': 'Al', 'games': 1},
            <String, Object?>{
              'key': 'zed',
              'name': 'Zed',
              'games': 2,
              'hidden': 'remove'
            },
          ];
        case 'GET /aliases':
          body = <Object?>[
            <String, Object?>{'from': 'bo', 'to': 'ann'}
          ];
        case 'GET /removed':
          body = <Object?>[
            <String, Object?>{
              'id': 'r1',
              'date': '2026-11-01',
              'players': <Object?>['Zed']
            }
          ];
        case 'POST /seasons':
          body = req.url.queryParameters['preview'] == '1'
              ? <String, Object?>{
                  'moves': <Object?>[
                    <String, Object?>{
                      'id': 'g1',
                      'date': '2026-12-01',
                      'players': <Object?>['Ann']
                    }
                  ]
                }
              : <String, Object?>{'id': 'm9'};
        case 'POST /owner-view':
          body = <String, Object?>{'url': 'https://x.test/s/s/all?t=abc'};
        case 'POST /group-key':
          body = <String, Object?>{
            'groupKey': 'NEWKEY',
            'join': 'https://x.test/j/s#NEWKEY'
          };
      }
      return http.Response(jsonEncode(body), 200);
    });
  }
  GroupSettings get settings => GroupSettings(prefs);
  Iterable<String> get calls =>
      requests.map((r) => '${r.method} ${r.url.path.split('/api/g/s').last}');
}

Future<_Env> _env({bool owner = false}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final env = _Env(await SharedPreferences.getInstance());
  await env.settings
      .join(_link(owner), groupName: 'Arrowfest', now: DateTime.utc(2026, 12, 1));
  return env;
}

Future<void> _pump(WidgetTester tester, _Env env, Widget home,
    {Locale locale = const Locale('en')}) async {
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      sharedPreferencesProvider.overrideWithValue(env.prefs),
      roomStoreProvider.overrideWithValue(env.store),
      roomRepositoryProvider.overrideWithValue(RoomRepository()),
      httpClientProvider.overrideWithValue(env.client),
      urlLauncherProvider.overrideWithValue((u) async {
        env.launched.add(u);
        return env.launchOk;
      }),
      textSharerProvider.overrideWithValue((text, _) async {
        env.shared.add(text);
      }),
      scoreboardWebViewProvider.overrideWithValue(env.views.create),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: home),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(AlertDialog), matching: find.text(label)));
  await tester.pumpAndSettle();
}

void main() {
  group('status line', () {
    testWidgets('all sent when nothing is eligible', (tester) async {
      final env = await _env();
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text('All games sent'), findsOneWidget);
      expect(find.text('Arrowfest'), findsOneWidget);
    });

    testWidgets('waiting to send', (tester) async {
      final env = await _env();
      env.store.rooms['a'] = game('a');
      env.store.rooms['b'] = game('b');
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text('2 waiting to send'), findsOneWidget);
    });

    testWidgets('hosted on another phone', (tester) async {
      final env = await _env();
      env.store.rooms['a'] = game('a');
      await env.settings
          .setStates(<String, GameState>{'a': const GameState('hostedElsewhere', 0)});
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text('1 hosted on another phone'), findsOneWidget);
    });

    testWidgets('invalid games are counted instead of "all sent"',
        (tester) async {
      final env = await _env();
      env.store.rooms['a'] = game('a');
      env.store.rooms['b'] = game('b');
      await env.settings.setStates(<String, GameState>{
        'a': const GameState('invalid', 0),
        'b': const GameState('invalid', 0),
      });
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text("2 games couldn't be added"), findsOneWidget);
      expect(find.text('All games sent'), findsNothing);
    });

    testWidgets('one invalid game, singular; zh', (tester) async {
      final env = await _env();
      env.store.rooms['a'] = game('a');
      await env.settings
          .setStates(<String, GameState>{'a': const GameState('invalid', 0)});
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text("1 game couldn't be added"), findsOneWidget);
      await _pump(tester, env, GroupScreen(onLeft: () {}),
          locale: const Locale('zh'));
      expect(find.text('1 局无法加入群组'), findsOneWidget);
    });

    testWidgets('rejected', (tester) async {
      final env = await _env();
      await env.settings.setRejected(true);
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text("Couldn't upload: check the group link"), findsOneWidget);
    });

    testWidgets('zh', (tester) async {
      final env = await _env();
      await _pump(tester, env, GroupScreen(onLeft: () {}),
          locale: const Locale('zh'));
      expect(find.text('所有对局已发送'), findsOneWidget);
    });
  });

  group('links', () {
    testWidgets('View opens the in-app viewer on the public url; Share shares it',
        (tester) async {
      final env = await _env();
      await _pump(tester, env, GroupScreen(onLeft: () {}));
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
      final env = await _env();
      await _pump(tester, env, GroupScreen(onLeft: () {}),
          locale: const Locale('zh'));
      await tester.tap(find.text('查看记分板'));
      await tester.pumpAndSettle();
      expect(env.views.last.loads.single.toString(),
          'https://x.test/s/s?lang=zh&app=1');
      expect(env.launched, isEmpty);
    });

    testWidgets('member has no owner items and calls nothing', (tester) async {
      final env = await _env();
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      expect(find.text('All-time'), findsNothing);
      expect(find.text('Owner tools'), findsNothing);
      expect(env.requests, isEmpty);
    });

    testWidgets('owner All-time opens the viewer on the owner-view url',
        (tester) async {
      final env = await _env(owner: true);
      await _pump(tester, env, GroupScreen(onLeft: () {}));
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
      final env = await _env(owner: true);
      env.failing['POST /owner-view'] = 500;
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      await tester.tap(find.text('All-time'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load the scoreboard"), findsOneWidget);
      expect(env.views.last.loads, isEmpty);
      env.failing.clear();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(env.calls.where((c) => c == 'POST /owner-view').length, 2);
      expect(env.views.last.loads.single.path, '/s/s/all');
    });

    testWidgets('Open in browser failure in the viewer shows a message',
        (tester) async {
      final env = await _env();
      env.launchOk = false;
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      await tester.tap(find.text('View scoreboard'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('viewer-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open in browser'));
      await tester.pumpAndSettle();
      expect(env.launched.single.toString(), 'https://x.test/s/s?lang=en');
      expect(find.text("That didn't work. Check your connection and try again."),
          findsOneWidget);
    });

    testWidgets('Owner tools row opens owner tools', (tester) async {
      final env = await _env(owner: true);
      await _pump(tester, env, GroupScreen(onLeft: () {}));
      await tester.tap(find.text('Owner tools'));
      await tester.pumpAndSettle();
      expect(find.byType(GroupOwnerToolsScreen), findsOneWidget);
    });

    testWidgets('leave needs confirmation', (tester) async {
      final env = await _env();
      bool left = false;
      await _pump(tester, env, GroupScreen(onLeft: () => left = true));
      await tester.ensureVisible(find.text('Leave group'));
      await tester.tap(find.text('Leave group'));
      await tester.pumpAndSettle();
      expect(env.settings.isJoined, isTrue);
      await _confirm(tester, 'Leave group');
      expect(env.settings.isJoined, isFalse);
      expect(left, isTrue);
    });
  });

  group('owner tools', () {
    Future<_Env> open(WidgetTester tester) async {
      final env = await _env(owner: true);
      tester.view.physicalSize = const Size(800, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, env, const GroupOwnerToolsScreen());
      return env;
    }

    testWidgets('public switch calls PUT /settings', (tester) async {
      final env = await open(tester);
      await tester.tap(find.byKey(const ValueKey<String>('public-switch')));
      await tester.pumpAndSettle();
      final r = env.requests.firstWhere((r) => r.method == 'PUT');
      expect(r.url.path, '/api/g/s/settings');
      expect(jsonDecode(r.body), <String, Object?>{'public': false});
      expect(r.headers['Authorization'], 'Bearer SECRETKEY');
      expect(find.text('SECRETKEY'), findsNothing);
    });

    const failText = "That didn't work. Check your connection and try again.";

    testWidgets('action answered with 500 shows a message and reverts',
        (tester) async {
      final env = await _env(owner: true);
      env.failing['PUT /settings'] = 500;
      tester.view.physicalSize = const Size(800, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, env, const GroupOwnerToolsScreen());
      await tester.tap(find.byKey(const ValueKey<String>('public-switch')));
      await tester.pumpAndSettle();
      expect(find.text(failText), findsOneWidget);
      expect(
          tester
              .widget<SwitchListTile>(
                  find.byKey(const ValueKey<String>('public-switch')))
              .value,
          isTrue);
    });

    testWidgets('action that throws shows a message', (tester) async {
      final env = await open(tester);
      env.throwing.add('DELETE /games/g1');
      await tester.tap(find.byTooltip('Remove').first);
      await tester.pumpAndSettle();
      await _confirm(tester, 'Remove');
      expect(find.text(failText), findsOneWidget);
    });

    testWidgets('initial load failures show a banner with retry',
        (tester) async {
      final env = await _env(owner: true);
      env.failing['GET /players'] = 500;
      env.throwing.add('GET /removed');
      tester.view.physicalSize = const Size(800, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, env, const GroupOwnerToolsScreen());
      expect(find.text("Couldn't load some group data. Check your connection."),
          findsOneWidget);
      env.failing.clear();
      env.throwing.clear();
      await tester.tap(find.byKey(const ValueKey<String>('retry-load')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('retry-load')), findsNothing);
    });

    testWidgets('delete season keeps selection when the call fails',
        (tester) async {
      final env = await open(tester);
      env.failing['DELETE /seasons/m3'] = 500;
      await tester.tap(find.byKey(const ValueKey<String>('del-season-m3')));
      await tester.pumpAndSettle();
      await _confirm(tester, 'Delete season');
      expect(find.text(failText), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('del-season-m3')), findsOneWidget);
    });

    testWidgets('preview is disabled until a season name is entered',
        (tester) async {
      await open(tester);
      OutlinedButton btn() => tester.widget<OutlinedButton>(find.ancestor(
          of: find.text('Preview'), matching: find.byType(OutlinedButton)));
      expect(btn().onPressed, isNull);
      await tester.enterText(
          find.byKey(const ValueKey<String>('season-name')), 'W');
      await tester.pump();
      expect(btn().onPressed, isNotNull);
    });

    testWidgets('hidden players list; Show again calls unhide; undo shows names',
        (tester) async {
      final env = await open(tester);
      expect(find.text('bo → Ann'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('unhide-zed')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('unhide-zed')));
      await tester.pumpAndSettle();
      expect(env.calls, contains('DELETE /players/zed/hide'));
    });

    testWidgets('start season previews then confirms', (tester) async {
      final env = await open(tester);
      await tester.enterText(
          find.byKey(const ValueKey<String>('season-name')), 'Winter');
      await tester.pump();
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Games that move to this season'), findsOneWidget);
      expect(find.text('2026-12-01'), findsWidgets);
      expect(
          env.requests.where((r) => r.url.path.endsWith('/seasons')).length, 1);
      await _confirm(tester, 'Start season');
      final posts =
          env.requests.where((r) => r.url.path.endsWith('/seasons')).toList();
      expect(posts.length, 2);
      expect(jsonDecode(posts.last.body)['name'], 'Winter');
    });

    testWidgets('delete season confirms', (tester) async {
      final env = await open(tester);
      await tester.tap(find.byKey(const ValueKey<String>('del-season-m3')));
      await tester.pumpAndSettle();
      expect(env.calls, isNot(contains('DELETE /seasons/m3')));
      await _confirm(tester, 'Delete season');
      expect(env.calls, contains('DELETE /seasons/m3'));
    });

    testWidgets('merge names from players, and undo', (tester) async {
      final env = await open(tester);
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
      final r = env.requests.firstWhere((r) => r.url.path.endsWith('/aliases') && r.method == 'POST');
      expect(jsonDecode(r.body), <String, Object?>{'from': 'al', 'to': 'ann'});
      await tester.tap(find.byKey(const ValueKey<String>('undo-bo')));
      await tester.pumpAndSettle();
      expect(env.calls, contains('DELETE /aliases/bo'));
    });

    testWidgets('remove player confirms and posts mode', (tester) async {
      final env = await open(tester);
      await tester.tap(find.byKey(const ValueKey<String>('hide-player')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ann (3 games)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anonymise'));
      await tester.pumpAndSettle();
      expect(env.calls, isNot(contains('POST /players/ann/hide')));
      await _confirm(tester, 'Anonymise');
      final r = env.requests.firstWhere((r) => r.url.path.endsWith('/hide'));
      expect(jsonDecode(r.body), <String, Object?>{'mode': 'anonymise'});
    });

    testWidgets('hiding the selected player clears the selection',
        (tester) async {
      final env = await open(tester);
      await tester.tap(find.byKey(const ValueKey<String>('hide-player')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ann (3 games)').last);
      await tester.pumpAndSettle();
      env.ahHidden = true; // the server now reports Ann as hidden
      await tester.tap(find.text('Remove').first);
      await tester.pumpAndSettle();
      await _confirm(tester, 'Remove');
      expect(tester.takeException(), isNull);
      expect(
          tester
              .widget<DropdownButton<String>>(
                  find.byKey(const ValueKey<String>('hide-player')))
              .value,
          isNull);
      expect(
          find.descendant(
              of: find.ancestor(
                  of: find.byKey(const ValueKey<String>('unhide-ann')),
                  matching: find.byType(ListTile)),
              matching: find.text('Removed')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('unhide-ann')), findsOneWidget);
    });

    testWidgets('remove a game confirms; restore removed game', (tester) async {
      final env = await open(tester);
      await tester.tap(find.byTooltip('Remove').first);
      await tester.pumpAndSettle();
      expect(env.calls, isNot(contains('DELETE /games/g1')));
      await _confirm(tester, 'Remove');
      expect(env.calls, contains('DELETE /games/g1'));
      expect(find.text('Restores the last version uploaded before removal.'),
          findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('restore-r1')));
      await tester.pumpAndSettle();
      expect(env.calls, contains('POST /games/r1/restore'));
    });

    testWidgets('rebind sends this deviceId, clears state and syncs',
        (tester) async {
      final env = await _env(owner: true);
      env.store.rooms['h1'] = game('h1');
      await env.settings.setStates(
          <String, GameState>{'h1': const GameState('hostedElsewhere', 0)});
      tester.view.physicalSize = const Size(800, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, env, const GroupOwnerToolsScreen());
      await tester.tap(find.byKey(const ValueKey<String>('rebind-h1')));
      await tester.pumpAndSettle();
      final r = env.requests.firstWhere((r) => r.url.path.endsWith('/rebind'));
      expect(jsonDecode(r.body), <String, Object?>{'deviceId': env.settings.deviceId});
      expect(env.settings.states, isEmpty);
      expect(env.requests.any((r) => r.method == 'PUT' && r.url.path.endsWith('/games/h1')), isTrue);
    });

    testWidgets('reset key confirms and shows the new join link',
        (tester) async {
      final env = await open(tester);
      await tester.tap(find.text('Reset key'));
      await tester.pumpAndSettle();
      expect(env.calls, isNot(contains('POST /group-key')));
      await _confirm(tester, 'Reset key');
      expect(find.text('https://x.test/j/s#NEWKEY'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(env.shared.single, 'https://x.test/j/s#NEWKEY');
      expect(env.settings.link!.key, 'SECRETKEY');
      expect(env.settings.link!.isOwner, isTrue);
    });
  });
}
