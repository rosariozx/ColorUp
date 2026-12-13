import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'group_link.dart';

/// The group this phone has joined, kept in `shared_preferences`.
class GroupSettings {
  static const String kBase = 'group.base';
  static const String kSlug = 'group.slug';
  static const String kKey = 'group.key';
  static const String kOwner = 'group.owner';
  static const String kDeviceId = 'group.deviceId';
  static const String kUploaded = 'group.uploaded';
  static const String kUploadedSlug = 'group.uploadedSlug';
  static const String kState = 'group.state';
  static const String kRejected = 'group.rejected';
  static const String kName = 'group.name';
  static const String kJoinedAt = 'group.joinedAt';
  static const String kNames = 'group.names';

  final SharedPreferences _prefs;
  GroupSettings(this._prefs);

  GroupLink? get link {
    final String? base = _prefs.getString(kBase);
    final String? slug = _prefs.getString(kSlug);
    final String? key = _prefs.getString(kKey);
    if (base == null || slug == null || key == null) return null;
    return GroupLink(
      base: Uri.parse(base),
      slug: slug,
      key: key,
      isOwner: _prefs.getBool(kOwner) ?? false,
    );
  }

  bool get isJoined => link != null;
  String? get groupName => _prefs.getString(kName);
  DateTime? get joinedAt {
    final String? s = _prefs.getString(kJoinedAt);
    return s == null ? null : DateTime.tryParse(s);
  }

  bool get rejected => _prefs.getBool(kRejected) ?? false;

  /// The group's player names as last fetched (add-player suggestions).
  List<String> get groupNames =>
      _prefs.getStringList(kNames) ?? const <String>[];
  Future<void> setGroupNames(List<String> names) =>
      _prefs.setStringList(kNames, names);

  /// Stable per-install id; created on first use, survives leave.
  String get deviceId {
    final String? id = _prefs.getString(kDeviceId);
    if (id != null) return id;
    final String fresh = const Uuid().v4();
    _prefs.setString(kDeviceId, fresh);
    return fresh;
  }

  Future<void> join(GroupLink link, {String? groupName, DateTime? now}) async {
    // Upload records belong to one group; joining another starts fresh.
    // Re-joining the same group (rotated key, leave and join) keeps the
    // original joinedAt so games settled since then stay eligible.
    final bool sameGroup = _prefs.getString(kUploadedSlug) == link.slug;
    if (!sameGroup) {
      await _prefs.remove(kUploaded);
      await _prefs.remove(kJoinedAt);
      await _prefs.remove(kNames);
    }
    await _prefs.setString(kUploadedSlug, link.slug);
    await _prefs.setString(kBase, link.base.toString());
    await _prefs.setString(kSlug, link.slug);
    await _prefs.setString(kKey, link.key);
    await _prefs.setBool(kOwner, link.isOwner);
    if (groupName != null) {
      await _prefs.setString(kName, groupName);
    } else {
      await _prefs.remove(kName);
    }
    if (_prefs.getString(kJoinedAt) == null) {
      await _prefs.setString(
          kJoinedAt, (now ?? DateTime.now()).toUtc().toIso8601String());
    }
    await _prefs.remove(kRejected);
    await _prefs.remove(kState);
  }

  /// Forgets the group but keeps [deviceId], the uploaded record and joinedAt
  /// (so re-joining the same group does not orphan games).
  Future<void> leave() async {
    for (final String k in <String>[
      kBase,
      kSlug,
      kKey,
      kOwner,
      kName,
      kRejected,
      kState,
      kNames,
    ]) {
      await _prefs.remove(k);
    }
  }

  Future<void> setRejected(bool value) =>
      value ? _prefs.setBool(kRejected, true) : _prefs.remove(kRejected);

  /// game id -> clientRevision last stored by the server.
  Map<String, int> get uploaded {
    final Map<String, Object?> m = _readMap(kUploaded);
    return <String, int>{
      for (final e in m.entries)
        if (e.value is num) e.key: (e.value as num).toInt(),
    };
  }

  Future<void> setUploaded(Map<String, int> value) =>
      _prefs.setString(kUploaded, jsonEncode(value));

  /// game id -> (state, revision it was recorded at).
  Map<String, GameState> get states {
    final Map<String, Object?> m = _readMap(kState);
    final Map<String, GameState> out = <String, GameState>{};
    for (final e in m.entries) {
      final Object? v = e.value;
      if (v is Map && v['state'] is String && v['revision'] is num) {
        out[e.key] =
            GameState(v['state'] as String, (v['revision'] as num).toInt());
      }
    }
    return out;
  }

  Future<void> setStates(Map<String, GameState> value) => _prefs.setString(
      kState,
      jsonEncode(<String, Object?>{
        for (final e in value.entries)
          e.key: <String, Object?>{
            'state': e.value.state,
            'revision': e.value.revision,
          },
      }));

  Map<String, Object?> _readMap(String key) {
    final String? raw = _prefs.getString(key);
    if (raw == null) return <String, Object?>{};
    try {
      final Object? d = jsonDecode(raw);
      return d is Map ? d.cast<String, Object?>() : <String, Object?>{};
    } catch (_) {
      return <String, Object?>{};
    }
  }
}

/// Per-game sync state: 'hostedElsewhere' or 'invalid', at a revision.
class GameState {
  final String state;
  final int revision;
  const GameState(this.state, this.revision);
}
