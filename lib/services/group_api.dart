import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/player.dart';
import '../models/room.dart';
import 'group_link.dart';
import 'group_settings.dart';

enum UploadResult {
  stored,
  unchanged,
  deleted,
  hostedElsewhere,

  /// 400/413: the server will not accept this payload; do not retry it until
  /// the game changes.
  invalid,

  /// 401/403/404: key or group no longer valid.
  rejected,

  /// Network error, 429 or 5xx: try again later.
  offline,
}

/// Players who actually played: have a submission and are not absent.
Iterable<Player> playedPlayers(Room room) => room.players
    .where((p) => p.submission != null && !p.submission!.markedAbsent);

/// False when a played player has no stored net (legacy room): uploading
/// zeros would be wrong, so such a game is not sent.
bool hasCompleteNets(Room room) {
  final Map<String, int> nets =
      room.settlement?.netsCents ?? const <String, int>{};
  return playedPlayers(room).every((p) => nets.containsKey(p.name));
}

/// The upload body for a settled [room]. `addToGroup` is not part of it.
Map<String, Object?> gamePayload(Room room) {
  final Map<String, int> nets =
      room.settlement?.netsCents ?? const <String, int>{};
  return <String, Object?>{
    'schema': 1,
    'id': room.id,
    'code': room.code,
    'createdAt': room.createdAt.toUtc().toIso8601String(),
    'tzOffsetMinutes': room.createdAt.toLocal().timeZoneOffset.inMinutes,
    'clientRevision': room.revision,
    'config': <String, Object?>{
      'startingAmount': room.config.startingAmount,
      'chipsPerUnit': room.config.chipsPerUnit,
    },
    'players': <Object?>[
      for (final Player p in playedPlayers(room))
        <String, Object?>{
          'name': p.name,
          'buyInCount': p.submission!.buyInCount,
          'remainingChips': p.submission!.remainingChips,
          'netCents': nets[p.name] ?? 0,
        },
    ],
  };
}

enum StatsStatus { ok, rejected, offline }

class StatsResult {
  final StatsStatus status;
  final String? groupName;

  /// `member` or `owner` when the server recognised the key; null otherwise.
  final String? role;
  final Map<String, Object?>? body;
  const StatsResult(this.status, {this.groupName, this.role, this.body});
}

enum OwnerStatus { ok, rejected, invalid, offline }

/// Outcome of `GET /join-link`.
enum JoinLinkStatus { ok, notStored, failed }

class JoinLinkResult {
  final JoinLinkStatus status;
  final String? url;
  const JoinLinkResult(this.status, [this.url]);
}

/// Outcome of an owner/member API call; [data] is the decoded JSON body.
class OwnerResult {
  final OwnerStatus status;
  final Object? data;
  const OwnerResult(this.status, [this.data]);
  bool get ok => status == OwnerStatus.ok;
  List<Map<String, Object?>> get list => data is List
      ? <Map<String, Object?>>[
          for (final Object? e in data as List)
            if (e is Map) e.cast<String, Object?>(),
        ]
      : <Map<String, Object?>>[];
  Map<String, Object?> get map =>
      data is Map ? (data as Map).cast<String, Object?>() : <String, Object?>{};
}

class GroupApi {
  static const Duration _timeout = Duration(seconds: 20);

  final http.Client _client;
  final GroupLink link;
  final String deviceId;

  GroupApi(this._client, this.link, this.deviceId);

  /// An API for the joined group, or null when no group is joined.
  static GroupApi? forSettings(http.Client client, GroupSettings settings) {
    final GroupLink? l = settings.link;
    return l == null ? null : GroupApi(client, l, settings.deviceId);
  }

  Uri _uri(String path) => Uri.parse('${link.base}/api/g/${link.slug}$path');

  Map<String, String> get _headers => <String, String>{
        'Authorization': 'Bearer ${link.key}',
        'X-Device-Id': deviceId,
      };

  Future<UploadResult> putGame(Room room) async {
    try {
      final http.Response r = await _client
          .put(
            _uri('/games/${room.id}'),
            headers: <String, String>{
              ..._headers,
              'content-type': 'application/json',
            },
            body: jsonEncode(gamePayload(room)),
          )
          .timeout(_timeout);
      switch (r.statusCode) {
        case 200:
          return _parseStatus(r.body);
        case 409:
          return UploadResult.hostedElsewhere;
        case 401:
        case 403:
        case 404:
          return UploadResult.rejected;
        case 429:
          return UploadResult.offline;
        default:
          if (r.statusCode >= 500) return UploadResult.offline;
          if (r.statusCode >= 400) return UploadResult.invalid;
          return UploadResult.offline;
      }
    } catch (_) {
      return UploadResult.offline;
    }
  }

  UploadResult _parseStatus(String body) {
    try {
      final Object? d = jsonDecode(body);
      final Object? s = d is Map ? d['status'] : null;
      switch (s) {
        case 'unchanged':
          return UploadResult.unchanged;
        case 'deleted':
          return UploadResult.deleted;
        default:
          return UploadResult.stored;
      }
    } catch (_) {
      return UploadResult.stored;
    }
  }

  /// `GET /stats`: validates the key and returns the group's display name.
  Future<StatsResult> stats() async {
    try {
      final http.Response r = await _client
          .get(_uri('/stats'), headers: _headers)
          .timeout(_timeout);
      if (r.statusCode == 200) {
        final Object? d = jsonDecode(r.body);
        if (d is! Map) return const StatsResult(StatsStatus.offline);
        final Object? g = d['group'];
        final Object? name = g is Map ? g['name'] : null;
        final Object? role = d['role'];
        return StatsResult(StatsStatus.ok,
            groupName: name is String ? name : null,
            role: role is String ? role : null,
            body: d.cast<String, Object?>());
      }
      if (r.statusCode == 401 || r.statusCode == 403 || r.statusCode == 404) {
        return const StatsResult(StatsStatus.rejected);
      }
      return const StatsResult(StatsStatus.offline);
    } catch (_) {
      return const StatsResult(StatsStatus.offline);
    }
  }

  // ---- owner / member tools -------------------------------------------

  Future<OwnerResult> _call(String method, String path,
      {Map<String, Object?>? body, Map<String, String>? query}) async {
    try {
      Uri uri = _uri(path);
      if (query != null) uri = uri.replace(queryParameters: query);
      final http.Request req = http.Request(method, uri)
        ..headers.addAll(_headers);
      if (body != null) {
        req.headers['content-type'] = 'application/json';
        req.body = jsonEncode(body);
      }
      final http.Response r = await http.Response.fromStream(
          await _client.send(req).timeout(_timeout));
      if (r.statusCode >= 200 && r.statusCode < 300) {
        Object? d;
        try {
          d = jsonDecode(r.body);
        } catch (_) {}
        return OwnerResult(OwnerStatus.ok, d);
      }
      if (r.statusCode == 401 || r.statusCode == 403 || r.statusCode == 404) {
        return const OwnerResult(OwnerStatus.rejected);
      }
      if (r.statusCode == 429 || r.statusCode >= 500) {
        return const OwnerResult(OwnerStatus.offline);
      }
      return const OwnerResult(OwnerStatus.invalid);
    } catch (_) {
      return const OwnerResult(OwnerStatus.offline);
    }
  }

  static String _seg(String s) => Uri.encodeComponent(s);

  /// `GET /stats?season=` (all fields; includes games and seasons).
  Future<OwnerResult> statsFor({String? season}) => _call('GET', '/stats',
      query: season == null ? null : <String, String>{'season': season});

  Future<OwnerResult> deleteGame(String id) =>
      _call('DELETE', '/games/${_seg(id)}');
  Future<OwnerResult> restoreGame(String id) =>
      _call('POST', '/games/${_seg(id)}/restore');
  Future<OwnerResult> removedGames() => _call('GET', '/removed');
  Future<OwnerResult> rebindGame(String id) =>
      _call('POST', '/games/${_seg(id)}/rebind',
          body: <String, Object?>{'deviceId': deviceId});

  Future<OwnerResult> previewSeason(String name, String startsOn) =>
      _call('POST', '/seasons',
          query: <String, String>{'preview': '1'},
          body: <String, Object?>{'name': name, 'startsOn': startsOn});
  Future<OwnerResult> addSeason(String name, String startsOn) =>
      _call('POST', '/seasons',
          body: <String, Object?>{'name': name, 'startsOn': startsOn});
  Future<OwnerResult> deleteSeason(String id) =>
      _call('DELETE', '/seasons/${_seg(id)}');

  Future<OwnerResult> players() => _call('GET', '/players');

  /// `GET /names` (member or owner): the group's visible player names, most
  /// games first, for the add-player suggestions.
  Future<OwnerResult> names() => _call('GET', '/names');
  Future<OwnerResult> aliases() => _call('GET', '/aliases');
  Future<OwnerResult> addAlias(String from, String to) =>
      _call('POST', '/aliases',
          body: <String, Object?>{'from': from, 'to': to});
  Future<OwnerResult> deleteAlias(String from) =>
      _call('DELETE', '/aliases/${_seg(from)}');
  Future<OwnerResult> hidePlayer(String key, String mode) =>
      _call('POST', '/players/${_seg(key)}/hide',
          body: <String, Object?>{'mode': mode});
  Future<OwnerResult> unhidePlayer(String key) =>
      _call('DELETE', '/players/${_seg(key)}/hide');

  Future<OwnerResult> setPublic(bool value) =>
      _call('PUT', '/settings', body: <String, Object?>{'public': value});
  Future<OwnerResult> resetGroupKey() => _call('POST', '/group-key');

  /// `GET /join-link` (owner): the current join link; [JoinLinkStatus.notStored]
  /// when the server only has the key's hash (save it with [saveJoinLink]).
  Future<JoinLinkResult> joinLink() async {
    try {
      final http.Response r = await _client
          .get(_uri('/join-link'), headers: _headers)
          .timeout(_timeout);
      if (r.statusCode == 200) {
        final Object? d = jsonDecode(r.body);
        final Object? j = d is Map ? d['join'] : null;
        if (j is String) return JoinLinkResult(JoinLinkStatus.ok, j);
      } else if (r.statusCode == 404) {
        final Object? d = jsonDecode(r.body);
        if (d is Map && d['error'] == 'not stored') {
          return const JoinLinkResult(JoinLinkStatus.notStored);
        }
      }
    } catch (_) {}
    return const JoinLinkResult(JoinLinkStatus.failed);
  }

  /// `PUT /join-link`: saves the group's CURRENT join link on the server once
  /// (no reset). [OwnerStatus.invalid] when it isn't this group's link.
  Future<OwnerResult> saveJoinLink(String link) =>
      _call('PUT', '/join-link', body: <String, Object?>{'join': link.trim()});
  Future<OwnerResult> ownerView() => _call('POST', '/owner-view');
}
