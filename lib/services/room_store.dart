import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/room.dart';

/// Disk persistence for [Room] objects.
///
/// Layout:
/// ```
///   <app docs>/rooms/active        (optional, holds the active room code)
///   <app docs>/rooms/<code>.json   (one per room — open OR settled)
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
  Future<void> deleteRoom(String code);
}

class _FileRoomStore implements RoomStore {
  static const String _dirName = 'rooms';
  static const String _activeFileName = 'active';

  Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final d = Directory('${docs.path}/$_dirName');
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  File _roomFile(Directory dir, String code) =>
      File('${dir.path}/$code.json');

  File _activeFile(Directory dir) =>
      File('${dir.path}/$_activeFileName');

  @override
  Future<Room?> loadActiveRoom() async {
    final dir = await _dir();
    final ptr = _activeFile(dir);
    if (!ptr.existsSync()) return null;
    final code = (await ptr.readAsString()).trim();
    if (code.isEmpty) return null;
    final file = _roomFile(dir, code);
    if (!file.existsSync()) return null;
    try {
      final json =
          jsonDecode(await file.readAsString()) as Map<String, Object?>;
      return Room.fromJson(json);
    } catch (e) {
      debugPrint('RoomStore: failed to load active room "$code": $e');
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

  @override
  Future<void> saveRoom(Room room) async {
    final dir = await _dir();
    final f = _roomFile(dir, room.code);
    await f.writeAsString(jsonEncode(room.toJson()));
    if (room.status == RoomStatus.open) {
      await _activeFile(dir).writeAsString(room.code);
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
  Future<void> deleteRoom(String code) async {
    final dir = await _dir();
    final f = _roomFile(dir, code);
    if (f.existsSync()) await f.delete();
    final ptr = _activeFile(dir);
    if (ptr.existsSync()) {
      final cur = (await ptr.readAsString()).trim();
      if (cur == code) await ptr.delete();
    }
  }
}
