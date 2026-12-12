import 'dart:convert';

import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/group_join_screen.dart';
import 'package:colorup/screens/history_screen.dart';
import 'package:colorup/services/group_link.dart';
import 'package:colorup/services/group_settings.dart';
import 'package:colorup/services/group_status.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/add_to_group_switch.dart';
import 'package:colorup/widgets/history_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/_group_fixtures.dart';

final GroupLink _link = GroupLink(
    base: Uri.parse('https://x.test'), slug: 's', key: 'k', isOwner: false);
final DateTime _old = DateTime.utc(2020, 1, 1);

class _Env {
  final SharedPreferences prefs;
  final FakeStore store = FakeStore();
  final RoomRepository repo;
  final List<http.Request> requests = <http.Request>[];
  late final MockClient client;
  _Env(this.prefs) : repo = RoomRepository() {
    client = MockClient((req) async {
      requests.add(req);
      if (req.method == 'GET') {
        return http.Response(
            jsonEncode(<String, Object?>{
              'group': <String, Object?>{'name': 'Arrowfest'}
            }),
            200);
      }
      return http.Response('{"status":"stored"}', 200);
    });
  }
  GroupSettings get settings => GroupSettings(prefs);
}

Future<_Env> _env({bool joined = false}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final env = _Env(await SharedPreferences.getInstance());
  if (joined) {
    await env.settings
        .join(_link, groupName: 'Arrowfest', now: DateTime.utc(2026, 12, 1));
  }
  return env;
}

Future<void> _pump(WidgetTester tester, _Env env, Widget home,
    {Locale locale = const Locale('en')}) async {
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      sharedPreferencesProvider.overrideWithValue(env.prefs),
      roomStoreProvider.overrideWithValue(env.store),
      roomRepositoryProvider.overrideWithValue(env.repo),
      httpClientProvider.overrideWithValue(env.client),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('AddToGroupSwitch', () {
    testWidgets('hidden when not joined', (tester) async {
      final env = await _env();
      await _pump(tester, env,
          Scaffold(body: AddToGroupSwitch(room: game('g1'))));
      expect(find.byType(SwitchListTile), findsNothing);
    });

    testWidgets('shows group name; default follows settledAt vs joinedAt',
        (tester) async {
      final env = await _env(joined: true);
      await _pump(
          tester,
          env,
          Scaffold(
              body: AddToGroupSwitch(
                  room: game('g1', settledAt: DateTime.utc(2026, 12, 5)))));
      expect(find.text('Add to Arrowfest'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          isTrue);
    });

    testWidgets('older game defaults off; toggling on writes addToGroup',
        (tester) async {
      final env = await _env(joined: true);
      final room = game('g1', settledAt: _old);
      await _pump(tester, env, Scaffold(body: AddToGroupSwitch(room: room)));
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          isFalse);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(room.addToGroup, isTrue);
      expect(room.revision, 1);
    });

    testWidgets('turning off an uploaded game shows the note', (tester) async {
      final env = await _env(joined: true);
      await env.settings.setUploaded(<String, int>{'g1': 0});
      final room = game('g1', settledAt: DateTime.utc(2026, 12, 5));
      await _pump(tester, env, Scaffold(body: AddToGroupSwitch(room: room)));
      expect(find.textContaining('stays on the scoreboard'), findsNothing);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(room.addToGroup, isFalse);
      expect(find.text('It stays on the scoreboard until the owner removes it.'),
          findsOneWidget);
    });

    testWidgets('turning off a never-uploaded game shows no note',
        (tester) async {
      final env = await _env(joined: true);
      final room = game('g1', settledAt: DateTime.utc(2026, 12, 5));
      await _pump(tester, env, Scaffold(body: AddToGroupSwitch(room: room)));
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(find.textContaining('stays on the scoreboard'), findsNothing);
    });

    testWidgets('zh label', (tester) async {
      final env = await _env(joined: true);
      await _pump(tester, env, Scaffold(body: AddToGroupSwitch(room: game('g1'))),
          locale: const Locale('zh'));
      expect(find.text('加入 Arrowfest 记分板'), findsOneWidget);
    });
  });

  group('join flow', () {
    testWidgets('invalid link shows an error and makes no call',
        (tester) async {
      final env = await _env();
      await _pump(tester, env, const GroupJoinScreen());
      await tester.enterText(find.byType(TextField), 'not a link');
      await tester.tap(find.text('Join'));
      await tester.pumpAndSettle();
      expect(find.text('That is not a valid group link.'), findsOneWidget);
      expect(env.requests, isEmpty);
    });

    testWidgets('picker: default none, select all, continue marks games',
        (tester) async {
      final env = await _env();
      env.store.rooms['a'] = game('a', settledAt: DateTime.utc(2020, 1, 1));
      env.store.rooms['b'] = game('b', settledAt: DateTime.utc(2020, 2, 1));
      env.store.rooms['c'] = game('c', settledAt: DateTime.utc(2020, 3, 1));
      await _pump(tester, env, const GroupJoinScreen());
      await tester.enterText(
          find.byType(TextField), 'https://x.test/j/s#k');
      await tester.tap(find.text('Join'));
      await tester.pumpAndSettle();
      expect(env.settings.isJoined, isTrue);
      expect(env.settings.groupName, 'Arrowfest');
      expect(find.text('Add past games'), findsOneWidget);

      Iterable<bool?> values() => tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .map((c) => c.value);
      expect(values().every((v) => v == false), isTrue);
      // Newest first: c, b, a.
      final order = tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .skip(1)
          .map((c) => (c.key as ValueKey<String>).value)
          .toList();
      expect(order, <String>['pick-c', 'pick-b', 'pick-a']);

      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      expect(values().every((v) => v == true), isTrue);
      await tester.tap(find.byKey(const ValueKey<String>('pick-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(env.store.rooms['a']!.addToGroup, isTrue);
      expect(env.store.rooms['b']!.addToGroup, isFalse);
      expect(env.store.rooms['c']!.addToGroup, isTrue);
      // Back to the joined placeholder.
      expect(find.text('Leave group'), findsOneWidget);
    });

    testWidgets('rejoin: addToGroup==true is preselected; unchecking sets false',
        (tester) async {
      final env = await _env(joined: true);
      env.store.rooms['a'] = game('a', addToGroup: true, settledAt: _old);
      env.store.rooms['b'] = game('b', settledAt: _old);
      await _pump(tester, env, const GroupJoinScreen());
      // Joined placeholder; force the picker via a fresh join of a new link.
      await tester.tap(find.text('Leave group'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog), matching: find.text('Leave group')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'https://x.test/j/s#k');
      await tester.tap(find.text('Join'));
      await tester.pumpAndSettle();
      bool? checked(String id) => tester
          .widget<CheckboxListTile>(find.byKey(ValueKey<String>('pick-$id')))
          .value;
      expect(checked('a'), isTrue);
      expect(checked('b'), isFalse);
      await tester.tap(find.byKey(const ValueKey<String>('pick-a')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(env.store.rooms['a']!.addToGroup, isFalse);
      expect(env.store.rooms['b']!.addToGroup, isFalse);
    });

    testWidgets('joined: Group screen shows name; Leave returns to the form',
        (tester) async {
      final env = await _env(joined: true);
      await _pump(tester, env, const GroupJoinScreen());
      expect(find.text('Arrowfest'), findsOneWidget);
      await tester.tap(find.text('Leave group'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog), matching: find.text('Leave group')));
      await tester.pumpAndSettle();
      expect(env.settings.isJoined, isFalse);
      expect(find.text('Join a group'), findsOneWidget);
    });
  });

  group('History', () {
    Widget row(GameMark m) => Scaffold(
        body: HistoryRow(room: game('g1'), onTap: () {}, mark: m));

    testWidgets('marks per state, tooltips', (tester) async {
      final env = await _env();
      for (final (GameMark m, IconData icon, String tip) in <(GameMark, IconData, String)>[
        (GameMark.pending, Icons.cloud_upload_outlined,
            'Waiting to upload to the scoreboard'),
        (GameMark.hostedElsewhere, Icons.warning_amber_rounded,
            'Hosted on another phone'),
        (GameMark.invalid, Icons.error_outline,
            "Can't be added to the scoreboard"),
      ]) {
        await _pump(tester, env, row(m));
        expect(find.byIcon(icon), findsOneWidget);
        expect(find.byTooltip(tip), findsOneWidget);
      }
      await _pump(tester, env, row(GameMark.none));
      expect(find.byIcon(Icons.cloud_upload_outlined), findsNothing);
    });

    testWidgets('screen: pending mark when joined, none when not',
        (tester) async {
      var env = await _env();
      env.store.rooms['g1'] = game('g1', revision: 1);
      await _pump(tester, env, const HistoryScreen());
      expect(find.byIcon(Icons.cloud_upload_outlined), findsNothing);

      env = await _env(joined: true);
      env.store.rooms['g1'] = game('g1', revision: 1);
      await _pump(tester, env, const HistoryScreen());
      expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
    });

    testWidgets('delete warning only for uploaded games', (tester) async {
      var env = await _env(joined: true);
      env.store.rooms['g1'] = game('g1');
      await env.settings.setUploaded(<String, int>{'g1': 0});
      await _pump(tester, env, const HistoryScreen());
      await tester.drag(find.textContaining('#G1'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Deleted. It stays on the Arrowfest scoreboard.'),
          findsOneWidget);

      env = await _env(joined: true);
      env.store.rooms['g2'] = game('g2');
      await _pump(tester, env, const HistoryScreen());
      await tester.drag(find.textContaining('#G2'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Deleted'), findsOneWidget);
    });
  });
}
