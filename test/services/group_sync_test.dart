import 'dart:async';
import 'dart:convert';

import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/group_api.dart';
import 'package:colorup/services/group_link.dart';
import 'package:colorup/services/group_settings.dart';
import 'package:colorup/services/group_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import '_group_fixtures.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String joinUrl = 'https://colorup.example.com/j/abc#KEY1';

void main() {
  late GroupSettings settings;
  late FakeStore store;

  Future<void> setUpPrefs([Map<String, Object> initial = const {}]) async {
    SharedPreferences.setMockInitialValues(initial);
    settings = GroupSettings(await SharedPreferences.getInstance());
    store = FakeStore();
  }

  Future<void> joined({DateTime? at}) async =>
      settings.join(GroupLink.parse(joinUrl)!,
          groupName: 'G', now: at ?? DateTime.utc(2026, 1, 1));

  GroupSync syncWith(http.Client c) => GroupSync(
      client: c,
      store: store,
      settings: settings,
      timerFactory: (d, cb) => Timer(d, cb));

  group('GroupLink', () {
    test('join link', () {
      final l = GroupLink.parse(joinUrl)!;
      expect(l.slug, 'abc');
      expect(l.key, 'KEY1');
      expect(l.isOwner, isFalse);
      expect(l.base.toString(), 'https://colorup.example.com');
    });
    test('owner link with path prefix', () {
      final l = GroupLink.parse('https://h.dev/app/o/abc#K')!;
      expect(l.isOwner, isTrue);
      expect(l.base.toString(), 'https://h.dev/app');
    });
    test('missing fragment, other paths, junk', () {
      expect(GroupLink.parse('https://h.dev/j/abc'), isNull);
      expect(GroupLink.parse('https://h.dev/x/abc#K'), isNull);
      expect(GroupLink.parse('https://h.dev/#K'), isNull);
      expect(GroupLink.parse('not a url'), isNull);
    });
    test('https only', () {
      expect(GroupLink.parse('http://h.dev/j/abc#K'), isNull);
      expect(GroupLink.parse('ftp://h.dev/j/abc#K'), isNull);
      expect(GroupLink.parse('https://h.dev/j/abc#K'), isNotNull);
    });
  });

  group('GroupSettings', () {
    test('join persists across restart; leave clears keys only', () async {
      await setUpPrefs();
      final id = settings.deviceId;
      await joined();
      await settings.setUploaded(<String, int>{'g': 3});
      final again = GroupSettings(await SharedPreferences.getInstance());
      expect(again.link!.slug, 'abc');
      expect(again.link!.key, 'KEY1');
      expect(again.groupName, 'G');
      await again.leave();
      expect(again.link, isNull);
      expect(again.deviceId, id);
      expect(again.uploaded, <String, int>{'g': 3});
    });
    test('joining a different group resets uploaded', () async {
      await setUpPrefs();
      await joined();
      await settings.setUploaded(<String, int>{'g': 3});
      await settings.join(GroupLink.parse('https://h.dev/j/other#K')!);
      expect(settings.uploaded, isEmpty);
    });
  });

  test('payload omits absent/unsubmitted players and carries cents', () {
    final p = gamePayload(game('g1', revision: 2));
    expect(p['clientRevision'], 2);
    expect(p['schema'], 1);
    expect(p['createdAt'], '2026-12-01T20:00:00.000Z');
    expect(p.containsKey('addToGroup'), isFalse);
    expect(p['players'], <Object?>[
      <String, Object?>{
        'name': 'Ann',
        'buyInCount': 1,
        'remainingChips': 120,
        'netCents': 200
      },
      <String, Object?>{
        'name': 'Bob',
        'buyInCount': 1,
        'remainingChips': 80,
        'netCents': -200
      },
    ]);
  });

  test('addToGroup round-trips through JSON', () {
    for (final v in <bool?>[true, false, null]) {
      final r = Room.fromJson(game('g1', addToGroup: v).toJson());
      expect(r.addToGroup, v);
    }
  });

  test('no group: MockClient never called', () async {
    await setUpPrefs();
    store.rooms['g1'] = game('g1');
    final s = syncWith(MockClient((_) async {
      fail('no request expected');
    }));
    await s.run();
  });

  test('uploads once with headers, records revision, then idle', () async {
    await setUpPrefs();
    await joined();
    store.rooms['g1'] = game('g1');
    final calls = <http.Request>[];
    final s = syncWith(MockClient((req) async {
      calls.add(req);
      return http.Response(
          jsonEncode({'status': 'stored', 'revision': 1}), 200);
    }));
    await s.run();
    await s.run();
    expect(calls, hasLength(1));
    expect(calls.single.method, 'PUT');
    expect(calls.single.url.toString(),
        'https://colorup.example.com/api/g/abc/games/g1');
    expect(calls.single.headers['Authorization'], 'Bearer KEY1');
    expect(calls.single.headers['X-Device-Id'], settings.deviceId);
    expect(settings.uploaded, <String, int>{'g1': 0});
  });

  test('sync heals after a crash and an edit during upload', () async {
    await setUpPrefs();
    await joined();
    store.rooms['g1'] = game('g1');
    final sent = <int>[];
    late GroupSync s;
    s = syncWith(MockClient((req) async {
      final rev = (jsonDecode(req.body) as Map)['clientRevision'] as int;
      sent.add(rev);
      if (sent.length == 1) {
        // Edit commits mid-upload.
        store.rooms['g1'] = game('g1', revision: 1);
        s.run();
      }
      return http.Response(
          jsonEncode({'status': 'stored', 'revision': 1}), 200);
    }));
    await s.run();
    expect(sent, <int>[0, 1]);
    expect(settings.uploaded['g1'], 1);

    // "Crash": a fresh sync with the same prefs resends nothing now, but a
    // new revision on disk is picked up.
    store.rooms['g1'] = game('g1', revision: 2);
    await syncWith(MockClient((req) async {
      sent.add((jsonDecode(req.body) as Map)['clientRevision'] as int);
      return http.Response(
          jsonEncode({'status': 'replaced', 'revision': 2}), 200);
    })).run();
    expect(sent, <int>[0, 1, 2]);
  });

  test('401 sets rejected and keeps games pending', () async {
    await setUpPrefs();
    await joined();
    store.rooms['g1'] = game('g1');
    store.rooms['g2'] = game('g2');
    var n = 0;
    final s = syncWith(MockClient((_) async {
      n++;
      return http.Response('{}', 401);
    }));
    await s.run();
    expect(n, 1);
    expect(settings.rejected, isTrue);
    expect(settings.uploaded, isEmpty);
    await s.run();
    expect(n, 1);
  });

  test('409 marks only that game; state clears when revision moves', () async {
    await setUpPrefs();
    await joined();
    store.rooms['g1'] = game('g1');
    store.rooms['g2'] = game('g2');
    final urls = <String>[];
    final s = syncWith(MockClient((req) async {
      urls.add(req.url.path);
      if (req.url.path.endsWith('/g1')) {
        return http.Response(jsonEncode({'status': 'hostedElsewhere'}), 409);
      }
      return http.Response(
          jsonEncode({'status': 'stored', 'revision': 1}), 200);
    }));
    await s.run();
    expect(settings.states['g1']!.state, 'hostedElsewhere');
    expect(settings.uploaded.keys, <String>['g2']);
    await s.run();
    expect(urls, hasLength(2));
    store.rooms['g1'] = game('g1', revision: 1);
    await s.run();
    expect(urls, hasLength(3));
  });

  test('400 marks invalid, not retried until revision changes', () async {
    await setUpPrefs();
    await joined();
    store.rooms['g1'] = game('g1');
    var n = 0;
    final s = syncWith(MockClient((_) async {
      n++;
      return http.Response('{}', 400);
    }));
    await s.run();
    await s.run();
    expect(n, 1);
    expect(settings.states['g1']!.state, 'invalid');
    store.rooms['g1'] = game('g1', revision: 1);
    await s.run();
    expect(n, 2);
  });

  test('429 and 5xx are offline: stop and schedule retry', () async {
    await setUpPrefs();
    await joined();
    store.rooms['g1'] = game('g1');
    store.rooms['g2'] = game('g2');
    var n = 0;
    final delays = <Duration>[];
    final s = GroupSync(
        client: MockClient((_) async {
          n++;
          return http.Response('x', n == 1 ? 429 : 503);
        }),
        store: store,
        settings: settings,
        timerFactory: (d, cb) {
          delays.add(d);
          return Timer(const Duration(days: 1), cb);
        });
    await s.run();
    expect(n, 1);
    expect(delays, <Duration>[const Duration(seconds: 5)]);
    expect(settings.uploaded, isEmpty);
    expect(settings.rejected, isFalse);
    s.dispose();
  });

  test('addToGroup false never uploads; null respects joinedAt', () async {
    await setUpPrefs();
    await joined(at: DateTime.utc(2026, 12, 5));
    store.rooms['no'] = game('no', addToGroup: false);
    store.rooms['old'] = game('old'); // settled 12-02, before join
    store.rooms['picked'] = game('picked', addToGroup: true);
    store.rooms['new'] = game('new', settledAt: DateTime.utc(2026, 12, 6));
    final ids = <String>[];
    await syncWith(MockClient((req) async {
      ids.add(req.url.pathSegments.last);
      return http.Response(
          jsonEncode({'status': 'stored', 'revision': 1}), 200);
    })).run();
    expect(ids.toSet(), <String>{'picked', 'new'});
  });

  test('concurrent run() calls upload each game once', () async {
    await setUpPrefs();
    await joined();
    store.rooms['g1'] = game('g1');
    store.rooms['g2'] = game('g2');
    final ids = <String>[];
    final s = syncWith(MockClient((req) async {
      ids.add(req.url.pathSegments.last);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      return http.Response(
          jsonEncode({'status': 'stored', 'revision': 1}), 200);
    }));
    await Future.wait(<Future<void>>[s.run(), s.run(), s.run()]);
    expect(ids..sort(), <String>['g1', 'g2']);
  });

  test('re-join same slug with a rotated key keeps joinedAt: game uploads',
      () async {
    await setUpPrefs();
    await joined(at: DateTime.utc(2026, 12, 1));
    store.rooms['g1'] = game('g1', settledAt: DateTime.utc(2026, 12, 3));
    var rotated = false;
    final s = syncWith(MockClient((req) async {
      if (!rotated) return http.Response('{}', 401);
      expect(req.headers['Authorization'], 'Bearer NEWKEY');
      return http.Response(
          jsonEncode({'status': 'stored', 'revision': 1}), 200);
    }));
    await s.run();
    expect(settings.rejected, isTrue);
    rotated = true;
    await settings.join(
        GroupLink.parse('https://colorup.example.com/j/abc#NEWKEY')!,
        now: DateTime.utc(2026, 12, 10));
    await s.run();
    expect(settings.uploaded['g1'], 0);
    // leave then re-join the same group also keeps it
    await settings.leave();
    await settings.join(GroupLink.parse(joinUrl)!,
        now: DateTime.utc(2026, 12, 20));
    expect(settings.joinedAt, DateTime.utc(2026, 12, 1));
  });

  test('join without a name removes the previous group name', () async {
    await setUpPrefs();
    await joined();
    expect(settings.groupName, 'G');
    await settings.join(GroupLink.parse(joinUrl)!);
    expect(settings.groupName, isNull);
  });

  test('legacy room without nets is not uploaded; state invalid', () async {
    await setUpPrefs();
    await joined();
    final r = game('g1');
    r.settlement = Settlement(transfers: <Transfer>[]);
    store.rooms['g1'] = r;
    final s = syncWith(MockClient((_) async => fail('no request expected')));
    await s.run();
    expect(settings.states['g1']!.state, 'invalid');
  });

  test('group switched mid-pass: nothing written for the old group', () async {
    await setUpPrefs();
    await joined();
    store.rooms['g1'] = game('g1');
    store.rooms['g2'] = game('g2');
    var n = 0;
    final s = syncWith(MockClient((_) async {
      n++;
      await settings
          .join(GroupLink.parse('https://colorup.example.com/j/other#K')!);
      return http.Response(
          jsonEncode({'status': 'stored', 'revision': 1}), 200);
    }));
    await s.run();
    expect(n, 1);
    expect(settings.uploaded, isEmpty);
  });

  test('late 401 for the old key after re-join with a new key: not rejected',
      () async {
    await setUpPrefs();
    await joined();
    store.rooms['g1'] = game('g1');
    final s = syncWith(MockClient((_) async {
      await settings
          .join(GroupLink.parse('https://colorup.example.com/j/abc#NEWKEY')!);
      return http.Response('{}', 401);
    }));
    await s.run();
    expect(settings.rejected, isFalse);
    expect(settings.link!.key, 'NEWKEY');
  });

  group('joinFromLink', () {
    test('stores group name and joinedAt, then syncs', () async {
      await setUpPrefs();
      final s = syncWith(MockClient((req) async {
        expect(req.url.path, '/api/g/abc/stats');
        return http.Response(
            jsonEncode({
              'group': {'name': 'Friday Poker', 'slug': 'abc'}
            }),
            200);
      }));
      expect(await s.joinFromLink(joinUrl), JoinOutcome.joined);
      expect(settings.groupName, 'Friday Poker');
      expect(settings.joinedAt, isNotNull);
      expect(settings.link!.slug, 'abc');
    });
    test('bad link, 401 and offline do not join', () async {
      await setUpPrefs();
      expect(
          await syncWith(MockClient((_) async => fail('no call')))
              .joinFromLink('nonsense'),
          JoinOutcome.invalidLink);
      expect(
          await syncWith(MockClient((_) async => http.Response('', 401)))
              .joinFromLink(joinUrl),
          JoinOutcome.rejected);
      expect(
          await syncWith(MockClient((_) async => throw Exception('down')))
              .joinFromLink(joinUrl),
          JoinOutcome.offline);
      expect(settings.link, isNull);
    });
    // The server answers 401 for a key it does not know, public group or not.
    test('bad key on a public group is rejected', () async {
      await setUpPrefs();
      final s = syncWith(MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer KEY1');
        return http.Response(jsonEncode({'error': 'unauthorized'}), 401);
      }));
      expect(await s.joinFromLink(joinUrl), JoinOutcome.rejected);
      expect(settings.link, isNull);
    });
    group('owner link needs role owner', () {
      const String ownerUrl = 'https://colorup.example.com/o/abc#KEY1';
      Future<JoinOutcome> joinAs(Object? role) async {
        await setUpPrefs();
        return syncWith(MockClient((req) async {
          if (req.url.path != '/api/g/abc/stats') {
            return http.Response('{}', 404);
          }
          return http.Response(
              jsonEncode({
                'group': {'name': 'G', 'slug': 'abc'},
                if (role != null) 'role': role,
              }),
              200);
        })).joinFromLink(ownerUrl);
      }

      test('member key on an owner link fails', () async {
        expect(await joinAs('member'), JoinOutcome.invalidLink);
        expect(settings.link, isNull);
      });
      test('no role (no or unknown key) fails', () async {
        expect(await joinAs(null), JoinOutcome.invalidLink);
        expect(settings.link, isNull);
      });
      test('owner key joins', () async {
        expect(await joinAs('owner'), JoinOutcome.joined);
        expect(settings.link!.isOwner, isTrue);
      });
    });
  });

  group('refreshNames', () {
    test('fetches with the group key, caches, and survives restart', () async {
      await setUpPrefs();
      await joined();
      final calls = <http.Request>[];
      final s = syncWith(MockClient((req) async {
        calls.add(req);
        return http.Response(
            jsonEncode({
              'names': ['Ian', 'Amy', 7, ' ']
            }),
            200);
      }));
      expect(await s.refreshNames(), ['Ian', 'Amy']);
      expect(calls.single.method, 'GET');
      expect(calls.single.url.toString(),
          'https://colorup.example.com/api/g/abc/names');
      expect(calls.single.headers['Authorization'], 'Bearer KEY1');
      final again = GroupSettings(await SharedPreferences.getInstance());
      expect(again.groupNames, ['Ian', 'Amy']);
    });

    test('offline, older server (404) or junk: keeps the cache', () async {
      await setUpPrefs();
      await joined();
      await settings.setGroupNames(['Old']);
      for (final http.Response res in <http.Response>[
        http.Response('', 500),
        http.Response('{"error":"not found"}', 404),
        http.Response('not json', 200),
      ]) {
        final s = syncWith(MockClient((_) async => res));
        expect(await s.refreshNames(), ['Old']);
      }
      final s = syncWith(MockClient((_) async => throw Exception('down')));
      expect(await s.refreshNames(), ['Old']);
      expect(settings.groupNames, ['Old']);
      // A 404 must not mark the join rejected.
      expect(settings.rejected, isFalse);
    });

    test('not joined: none, and no request', () async {
      await setUpPrefs();
      final s = syncWith(MockClient((_) async => fail('no request expected')));
      expect(await s.refreshNames(), isEmpty);
    });

    test('leaving or joining another group drops the cached names', () async {
      await setUpPrefs();
      await joined();
      await settings.setGroupNames(['Ian']);
      await settings.join(GroupLink.parse(joinUrl)!, groupName: 'G');
      expect(settings.groupNames, ['Ian']); // same group re-join keeps them
      await settings.join(
          GroupLink.parse('https://colorup.example.com/j/other#K')!,
          groupName: 'O');
      expect(settings.groupNames, isEmpty);
      await settings.setGroupNames(['Zed']);
      await settings.leave();
      expect(settings.groupNames, isEmpty);
    });
  });
}
