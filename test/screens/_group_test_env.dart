/// Shared fake environment for the Group screen and owner tools tests.
library;

import 'dart:async';
import 'dart:convert';

import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/providers/app_providers.dart';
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

class GroupTestEnv {
  final SharedPreferences prefs;
  final FakeStore store = FakeStore();
  final List<http.Request> requests = <http.Request>[];
  final List<Uri> launched = <Uri>[];
  final List<String> shared = <String>[];
  final FakeWebViews views = FakeWebViews();
  final Map<String, int> failing = <String, int>{};
  final Set<String> throwing = <String>{};

  /// Requests whose key is here wait until the completer completes.
  final Map<String, Completer<void>> holds = <String, Completer<void>>{};
  bool launchOk = true;
  bool ahHidden = false;

  /// When set, `GET /players` returns this list instead of Ann/Al/Zed.
  List<Map<String, Object?>>? players;

  /// When set, `GET /stats` lists these games instead of the single `g1`.
  List<Map<String, Object?>>? statsGames;

  /// When set, `GET /removed` returns this list instead of the single `r1`.
  List<Map<String, Object?>>? removed;

  /// False: the server has no stored join key (`GET /join-link` is 404
  /// "not stored") until a correct `PUT /join-link` saves it.
  bool joinStored = true;

  /// `stats.group.currency`; null leaves the field out.
  String? currency = 'dollar';
  late final MockClient client;
  GroupTestEnv(this.prefs) {
    client = MockClient((req) async {
      requests.add(req);
      final String key = '${req.method} ${req.url.path.split('/api/g/s').last}';
      final Completer<void>? hold = holds[key];
      if (hold != null) await hold.future;
      if (throwing.contains(key)) throw http.ClientException('boom');
      if (failing.containsKey(key)) return http.Response('{}', failing[key]!);
      Object body = <String, Object?>{'status': 'ok'};
      switch (key) {
        case 'GET /stats':
          body = <String, Object?>{
            'group': <String, Object?>{
              'name': 'Arrowfest',
              'slug': 's',
              'public': true,
              if (currency != null) 'currency': currency,
            },
            'season': <String, Object?>{'id': '2026', 'name': '2026'},
            'seasons': <Object?>[
              <String, Object?>{'id': '2026', 'name': '2026'},
              <String, Object?>{'id': 'm3', 'name': 'Spring'},
            ],
            'games': statsGames ??
                <Object?>[
                  statsGame('g1', '2026-12-01', <(String, int, int)>[
                    ('Ann', 6400, 1),
                    ('Bo', -4200, 2),
                    ('Cy', -2200, 1),
                  ]),
                ],
          };
        case 'GET /players':
          body = players ??
              <Object?>[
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
          body = removed ??
              <Object?>[
                <String, Object?>{
                  'id': 'r1',
                  'date': '2026-11-01',
                  'players': <Object?>[
                    <String, Object?>{
                      'name': 'Zed',
                      'netCents': 1500,
                      'buyIns': 1
                    },
                    <String, Object?>{
                      'name': 'Ann',
                      'netCents': -1500,
                      'buyIns': 2
                    },
                  ]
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
        case 'GET /join-link':
          if (!joinStored) {
            return http.Response('{"error":"not stored"}', 404);
          }
          body = <String, Object?>{'join': 'https://x.test/j/s#JOINKEY'};
        case 'PUT /join-link':
          final Object? j = (jsonDecode(req.body) as Map)['join'];
          if (j is! String || !j.endsWith('#JOINKEY')) {
            return http.Response(
                '{"error":"not this group\'s join link"}', 400);
          }
          joinStored = true;
          body = <String, Object?>{'join': 'https://x.test/j/s#JOINKEY'};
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

/// A `stats.games` entry: players are (name, netCents, buyIns).
Map<String, Object?> statsGame(
        String id, String date, List<(String, int, int)> players) =>
    <String, Object?>{
      'id': id,
      'date': date,
      'players': <Object?>[
        for (final (String n, int c, int b) in players)
          <String, Object?>{
            'key': n.toLowerCase(),
            'name': n,
            'netCents': c,
            'buyIns': b
          },
      ],
    };

Future<GroupTestEnv> groupTestEnv({bool owner = false}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final env = GroupTestEnv(await SharedPreferences.getInstance());
  await env.settings.join(_link(owner),
      groupName: 'Arrowfest', now: DateTime.utc(2026, 12, 1));
  return env;
}

Future<void> pumpGroup(WidgetTester tester, GroupTestEnv env, Widget home,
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

Future<void> confirmDialog(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(AlertDialog), matching: find.text(label)));
  await tester.pumpAndSettle();
}

const String groupFailText =
    "That didn't work. Check your connection and try again.";

/// An owner environment pumped on [home] in a tall window.
Future<GroupTestEnv> pumpOwner(WidgetTester tester, Widget home,
    {GroupTestEnv? env, Locale locale = const Locale('en')}) async {
  final GroupTestEnv e = env ?? await groupTestEnv(owner: true);
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpGroup(tester, e, home, locale: locale);
  return e;
}
