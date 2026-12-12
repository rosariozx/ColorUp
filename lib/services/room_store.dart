import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/room.dart';

/// Disk persistence for [Room] objects.
///
/// Layout:
/// ```
///   <app docs>/rooms/active        (optional, holds the active room id)
///   <app docs>/rooms/<id>.json     (one per game — open OR settled)
/// ```
///
/// One file per room: atomic per-row writes, deletes are unlinks, parse cost
/// stays small. Corrupt files are skipped from list reads (logged + ignored)
/// rather than crashing the app.
abstract class RoomStore {
  factory RoomStore.create() = _FileRoomStore;

  Future<Room?> loadActiveRoom();
  Future<List<Room>> loadSettledRooms(); // newest settledAt first
  Future<void> saveRoom(Room room);
  Future<void> markSettled(Room room);
  Future<void> deleteRoom(String id);

  /// One-time upgrade of `<code>.json` files (and a code in `active`) to the
  /// id-keyed layout. Never throws; corrupt files are left in place.
  Future<void> migrateLegacy();

  /// Codes of all open (unsettled) rooms on disk.
  Future<Set<String>> openRoomCodes();
}

class _FileRoomStore implements RoomStore {
  static const String _dirName = 'rooms';
  static const String _activeFileName = 'active';

  static final RegExp _uuidRe = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final d = Directory('${docs.path}/$_dirName');
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  File _roomFile(Directory dir, String id) => File('${dir.path}/$id.json');

  File _activeFile(Directory dir) =>
      File('${dir.path}/$_activeFileName');

  @override
  Future<Room?> loadActiveRoom() async {
    final dir = await _dir();
    final ptr = _activeFile(dir);
    if (!ptr.existsSync()) return null;
    final id = (await ptr.readAsString()).trim();
    if (id.isEmpty) return null;
    final file = _roomFile(dir, id);
    if (!file.existsSync()) return null;
    try {
      final json =
          jsonDecode(await file.readAsString()) as Map<String, Object?>;
      return Room.fromJson(json);
    } catch (e) {
      debugPrint('RoomStore: failed to load active room "$id": $e');
      return null;
    }
  }

  @override
  Future<List<Room>> loadSettledRooms() async {
    final dir = await _dir();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
    final rooms = <Room>[];
    for (final f in files) {
      try {
        final json =
            jsonDecode(await f.readAsString()) as Map<String, Object?>;
        final room = Room.fromJson(json);
        if (room.status == RoomStatus.settled) rooms.add(room);
      } catch (e) {
        debugPrint('RoomStore: skipping corrupt file ${f.path}: $e');
      }
    }
    rooms.sort((a, b) {
      final at = a.settledAt ?? a.createdAt;
      final bt = b.settledAt ?? b.createdAt;
      return bt.compareTo(at);
    });
    return rooms;
  }

  Future<void> _atomicWrite(File f, String content) async {
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<void> saveRoom(Room room) async {
    final dir = await _dir();
    final f = _roomFile(dir, room.id);
    await _atomicWrite(f, jsonEncode(room.toJson()));
    if (room.status == RoomStatus.open) {
      await _activeFile(dir).writeAsString(room.id);
    }
  }

  @override
  Future<void> markSettled(Room room) async {
    await saveRoom(room);
    final dir = await _dir();
    final ptr = _activeFile(dir);
    if (ptr.existsSync()) await ptr.delete();
  }

  @override
  Future<void> deleteRoom(String id) async {
    final dir = await _dir();
    final f = _roomFile(dir, id);
    if (f.existsSync()) await f.delete();
    final ptr = _activeFile(dir);
    if (ptr.existsSync()) {
      final cur = (await ptr.readAsString()).trim();
      if (cur == id) await ptr.delete();
    }
  }

  @override
  Future<Set<String>> openRoomCodes() async {
    final codes = <String>{};
    try {
      final dir = await _dir();
      for (final f in dir.listSync().whereType<File>()) {
        if (!f.path.endsWith('.json')) continue;
        try {
          final room = Room.fromJson(
              jsonDecode(await f.readAsString()) as Map<String, Object?>);
          if (room.status == RoomStatus.open) codes.add(room.code);
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('RoomStore: openRoomCodes failed: $e');
    }
    return codes;
  }

  @override
  Future<void> migrateLegacy() async {
    try {
      final dir = await _dir();
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();
      for (final f in files) {
        try {
          final name = f.uri.pathSegments.last;
          final base = name.substring(0, name.length - '.json'.length);
          if (_uuidRe.hasMatch(base)) continue;
          final room = Room.fromJson(
              jsonDecode(await f.readAsString()) as Map<String, Object?>);
          if (!_uuidRe.hasMatch(room.id)) continue;
          final target = _roomFile(dir, room.id);
          if (target.path == f.path) continue;
          var targetOk = false;
          if (target.existsSync()) {
            try {
              Room.fromJson(jsonDecode(await target.readAsString())
                  as Map<String, Object?>);
              targetOk = true;
            } catch (_) {}
          }
          if (!targetOk) {
            await _atomicWrite(target, jsonEncode(room.toJson()));
          }
          await f.delete();
        } catch (e) {
          debugPrint('RoomStore: migrate skipped ${f.path}: $e');
        }
      }
      final ptr = _activeFile(dir);
      if (ptr.existsSync()) {
        final cur = (await ptr.readAsString()).trim();
        if (cur.isNotEmpty && !_uuidRe.hasMatch(cur)) {
          String? newId;
          for (final f in dir.listSync().whereType<File>()) {
            if (!f.path.endsWith('.json')) continue;
            try {
              final room = Room.fromJson(
                  jsonDecode(await f.readAsString()) as Map<String, Object?>);
              if (room.code == cur && room.status == RoomStatus.open) {
                newId = room.id;
                break;
              }
            } catch (_) {}
          }
          if (newId != null) {
            await ptr.writeAsString(newId);
          } else {
            await ptr.delete();
          }
        }
      }
    } catch (e) {
      debugPrint('RoomStore: migrateLegacy failed: $e');
    }
  }
}
