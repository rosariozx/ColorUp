import 'dart:async';

import 'package:http/http.dart' as http;

import '../models/room.dart';
import 'group_api.dart';
import 'group_link.dart';
import 'group_settings.dart';
import 'room_store.dart';

enum JoinOutcome { joined, invalidLink, rejected, offline }

typedef RetryTimerFactory = Timer Function(Duration d, void Function() cb);

/// Uploads settled games to the joined group and heals anything missed
/// (crash, offline, edits). Never throws to callers; with no group joined it
/// makes no network call.
class GroupSync {
  static const Duration minBackoff = Duration(seconds: 5);
  static const Duration maxBackoff = Duration(minutes: 5);

  final http.Client _client;
  final RoomStore _store;
  final GroupSettings _settings;
  final RetryTimerFactory _timer;

  final StreamController<void> _done = StreamController<void>.broadcast();
  Future<void>? _current;
  bool _rerun = false;
  Timer? _retry;
  Duration _backoff = minBackoff;

  GroupSync({
    required http.Client client,
    required RoomStore store,
    required GroupSettings settings,
    RetryTimerFactory? timerFactory,
  })  : _client = client,
        _store = store,
        _settings = settings,
        _timer = timerFactory ?? Timer.new;

  GroupSettings get settings => _settings;

  /// Fires after each run (all passes) finishes.
  Stream<void> get onRunComplete => _done.stream;

  /// Single-flight: a call while a run is active waits for it, then one more
  /// pass runs so changes made meanwhile are picked up.
  Future<void> run() {
    final Future<void>? current = _current;
    if (current != null) {
      _rerun = true;
      return current;
    }
    final Future<void> f = _loop().whenComplete(() => _current = null);
    _current = f;
    return f;
  }

  Future<void> _loop() async {
    do {
      _rerun = false;
      try {
        await _pass();
      } catch (_) {
        // Never surface sync problems to callers.
      }
    } while (_rerun);
    if (!_done.isClosed) _done.add(null);
  }

  Future<void> _pass() async {
    final GroupLink? link = _settings.link;
    if (link == null || _settings.rejected) return;
    final DateTime? joinedAt = _settings.joinedAt;
    final GroupApi api = GroupApi(_client, link, _settings.deviceId);

    final List<Room> rooms = await _store.loadSettledRooms();
    final Map<String, int> uploaded = _settings.uploaded;
    final Map<String, GameState> states = _settings.states;

    // Clear per-game states the game has moved past.
    final Map<String, GameState> liveStates = <String, GameState>{};
    for (final Room r in rooms) {
      final GameState? s = states[r.id];
      if (s != null && r.revision <= s.revision) liveStates[r.id] = s;
    }
    if (liveStates.length != states.length) {
      await _settings.setStates(liveStates);
    }

    for (final Room room in rooms) {
      if (!_eligible(room, joinedAt)) continue;
      if (liveStates.containsKey(room.id)) continue;
      if (room.revision <= (uploaded[room.id] ?? -1)) continue;

      final int sent = room.revision;
      if (!hasCompleteNets(room)) {
        liveStates[room.id] = GameState('invalid', sent);
        await _settings.setStates(liveStates);
        continue;
      }
      if (!_stillOn(link)) return;
      final UploadResult result = await api.putGame(room);
      // The group may have changed during the request: drop the result.
      if (!_stillOn(link)) return;
      switch (result) {
        case UploadResult.stored:
        case UploadResult.unchanged:
        case UploadResult.deleted:
          uploaded[room.id] = sent;
          await _settings.setUploaded(uploaded);
        case UploadResult.hostedElsewhere:
        case UploadResult.invalid:
          liveStates[room.id] = GameState(
              result == UploadResult.invalid ? 'invalid' : 'hostedElsewhere',
              sent);
          await _settings.setStates(liveStates);
        case UploadResult.rejected:
          await _settings.setRejected(true);
          return;
        case UploadResult.offline:
          _scheduleRetry();
          return;
      }
    }
    _backoff = minBackoff;
    _retry?.cancel();
    _retry = null;
  }

  /// Fetches the group's player names for the add-player suggestions and
  /// caches them; returns the cached names when offline or on an older
  /// server, and none when no group is joined. Never throws.
  Future<List<String>> refreshNames() async {
    final GroupLink? link = _settings.link;
    if (link == null || _settings.rejected) return const <String>[];
    try {
      final OwnerResult r =
          await GroupApi(_client, link, _settings.deviceId).names();
      if (!_stillOn(link)) return _settings.groupNames;
      final Object? n = r.ok ? r.map['names'] : null;
      if (n is! List) return _settings.groupNames;
      final List<String> names = <String>[
        for (final Object? e in n)
          if (e is String && e.trim().isNotEmpty) e,
      ];
      await _settings.setGroupNames(names);
      return names;
    } catch (_) {
      return _settings.groupNames;
    }
  }

  /// Same group and same key: a re-join with a new key makes results for the
  /// old key stale (an old-key 401 must not mark the new join rejected).
  bool _stillOn(GroupLink link) =>
      _settings.link?.slug == link.slug && _settings.link?.key == link.key;

  bool _eligible(Room room, DateTime? joinedAt) {
    if (room.status != RoomStatus.settled || room.settlement == null) {
      return false;
    }
    final bool? add = room.addToGroup;
    if (add == false) return false;
    if (add == true) return true;
    final DateTime? settledAt = room.settledAt;
    if (settledAt == null || joinedAt == null) return false;
    return !settledAt.isBefore(joinedAt);
  }

  void _scheduleRetry() {
    if (_retry?.isActive ?? false) return;
    final Duration d = _backoff;
    _backoff = _backoff * 2 > maxBackoff ? maxBackoff : _backoff * 2;
    _retry = _timer(d, () {
      _retry = null;
      run();
    });
  }

  /// Validates [text] as an invite link against the server, stores the join
  /// (and the group's display name), then syncs.
  Future<JoinOutcome> joinFromLink(String text) async {
    final GroupLink? link = GroupLink.parse(text);
    if (link == null) return JoinOutcome.invalidLink;
    final StatsResult s =
        await GroupApi(_client, link, _settings.deviceId).stats();
    switch (s.status) {
      case StatsStatus.rejected:
        return JoinOutcome.rejected;
      case StatsStatus.offline:
        return JoinOutcome.offline;
      case StatsStatus.ok:
        // A public group answers 200 to anyone; only an owner key may join
        // through an owner link.
        if (link.isOwner && s.role != 'owner') return JoinOutcome.invalidLink;
        await _settings.join(link, groupName: s.groupName);
        unawaited(run());
        return JoinOutcome.joined;
    }
  }

  void dispose() {
    _done.close();
    _retry?.cancel();
    _retry = null;
  }
}
