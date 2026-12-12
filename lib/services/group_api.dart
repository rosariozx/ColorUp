import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/player.dart';
import '../models/room.dart';
import 'group_link.dart';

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
  final Map<String, Object?>? body;
  const StatsResult(this.status, {this.groupName, this.body});
}

class GroupApi {
  static const Duration _timeout = Duration(seconds: 20);

  final http.Client _client;
  final GroupLink link;
  final String deviceId;

  GroupApi(this._client, this.link, this.deviceId);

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
        return StatsResult(StatsStatus.ok,
            groupName: name is String ? name : null,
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
}
