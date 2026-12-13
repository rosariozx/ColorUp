import 'dart:math';
import 'package:mutex/mutex.dart';
import 'package:uuid/uuid.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../models/transfer.dart';
import 'room_code.dart';
import 'room_store.dart';
import 'settlement.dart';

enum RoomErrorCode {
  roomNotFound,
  roomClosed,
  roomAlreadySettled,
  nameInvalid,
  nameTaken,
  playerNotInRoom,
  buyInCountInvalid,
  remainingChipsInvalid,
  codeGenerationFailed,
  notEnoughActivePlayers,
  conservationFailed,
}

class RoomError implements Exception {
  final RoomErrorCode code;
  final String message;
  final Map<String, Object?>? extras;

  RoomError(this.code, this.message, {this.extras});

  @override
  String toString() => 'RoomError(${code.name}): $message';
}

class RoomRepository {
  final Map<String, Room> _rooms = {};
  final Mutex _mutex = Mutex();
  final Random _rng;
  final RoomStore? _store;

  /// Called (fire-and-forget) after a game is settled or a settled game is
  /// changed. Must not throw.
  final void Function()? onSettledChanged;

  RoomRepository({Random? rng, RoomStore? store, this.onSettledChanged})
      : _rng = rng ?? Random(),
        _store = store;

  void _notifySettled() {
    try {
      onSettledChanged?.call();
    } catch (_) {}
  }

  /// Insert a room loaded from disk into the in-memory map. Used during
  /// app boot to restore the active room without going through createRoom.
  void hydrate(Room room) {
    _rooms[room.code] = room;
  }

  Room? snapshot(String code) => _rooms[code];

  Future<String> createRoom({
    required int startingAmount,
    required double chipsPerUnit,
    required CurrencySymbol currencySymbol,
    List<dynamic>? chipDenominations,
    String? hostLocale,
  }) async {
    if (startingAmount < 1) throw ArgumentError('startingAmount must be ≥1');
    if (chipsPerUnit <= 0) throw ArgumentError('chipsPerUnit must be > 0');

    return _mutex.protect(() async {
      final taken = await _store?.openRoomCodes() ?? <String>{};
      for (var attempt = 0; attempt < 10; attempt++) {
        final code = generateRoomCode(_rng);
        if (_rooms.containsKey(code) || taken.contains(code)) continue;
        _rooms[code] = Room(
          id: const Uuid().v4(),
          code: code,
          createdAt: DateTime.now(),
          status: RoomStatus.open,
          config: RoomConfig(
            startingAmount: startingAmount,
            chipsPerUnit: chipsPerUnit,
            currencySymbol: currencySymbol,
            hostLocale: hostLocale,
          ),
          players: [],
        );
        await _store?.saveRoom(_rooms[code]!);
        return code;
      }
      throw RoomError(
        RoomErrorCode.codeGenerationFailed,
        'could not generate a unique code',
      );
    });
  }

  Future<void> joinRoom({
    required String code,
    required String name,
    bool fromBrowser = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 24) {
      throw RoomError(RoomErrorCode.nameInvalid, 'name must be 1–24 characters');
    }
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomClosed, 'room is closed');
      }
      final lower = trimmed.toLowerCase();
      if (room.players.any((p) => _holdsName(p, lower))) {
        throw RoomError(RoomErrorCode.nameTaken, 'name taken');
      }
      room.players.add(Player(
        name: trimmed,
        joinedAt: DateTime.now(),
        joinedFromBrowser: fromBrowser,
      ));
      await _store?.saveRoom(room);
    });
  }

  Future<void> submitPlayer({
    required String code,
    required String name,
    required int buyInCount,
    required int remainingChips,
  }) async {
    if (buyInCount < 0) {
      throw RoomError(RoomErrorCode.buyInCountInvalid, 'buy-in count must be ≥0');
    }
    if (remainingChips < 0) {
      throw RoomError(
        RoomErrorCode.remainingChipsInvalid,
        'remaining chips must be ≥0',
      );
    }
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomClosed, 'room is closed');
      }
      final lower = name.toLowerCase();
      // A guest may not have learned of a rename yet.
      final player = room.players.firstWhere(
        (p) => p.name.toLowerCase() == lower,
        orElse: () => room.players.firstWhere(
          (p) => p.formerNames.any((n) => n.toLowerCase() == lower),
          orElse: () => throw RoomError(
            RoomErrorCode.playerNotInRoom,
            'player not in room',
          ),
        ),
      );
      player.submission = PlayerSubmission(
        buyInCount: buyInCount,
        remainingChips: remainingChips,
        submittedAt: DateTime.now(),
      );
      await _store?.saveRoom(room);
    });
  }

  /// Renames a player in place. A browser player's old name is kept in
  /// [Player.formerNames] so their phone still finds them.
  Future<void> renamePlayer({
    required String code,
    required String name,
    required String newName,
  }) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed.length > 24) {
      throw RoomError(RoomErrorCode.nameInvalid, 'name must be 1–24 characters');
    }
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomClosed, 'room is closed');
      }
      final lower = name.toLowerCase();
      final index =
          room.players.indexWhere((p) => p.name.toLowerCase() == lower);
      if (index < 0) {
        throw RoomError(RoomErrorCode.playerNotInRoom, 'player not in room');
      }
      final newLower = trimmed.toLowerCase();
      final player = room.players[index];
      if (room.players
          .any((p) => !identical(p, player) && _holdsName(p, newLower))) {
        throw RoomError(RoomErrorCode.nameTaken, 'name taken');
      }
      final renamed = Player(
        name: trimmed,
        joinedAt: player.joinedAt,
        submission: player.submission,
        joinedFromBrowser: player.joinedFromBrowser,
        formerNames: [
          // Renaming back to an own former name makes it current again.
          ...player.formerNames.where((n) => n.toLowerCase() != newLower),
          if (player.joinedFromBrowser &&
              player.name.toLowerCase() != newLower)
            player.name,
        ],
      );
      room.players[index] = renamed;
      await _store?.saveRoom(room);
    });
  }

  /// Whether [p] is using, or still reserves, the lower-cased name [lower].
  bool _holdsName(Player p, String lower) =>
      p.name.toLowerCase() == lower ||
      p.formerNames.any((n) => n.toLowerCase() == lower);

  Future<void> removePlayer({required String code, required String name}) async {
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomClosed, 'room is closed');
      }
      // Match case-insensitively, consistent with joinRoom/submitPlayer's
      // name handling.
      final String lower = name.toLowerCase();
      room.players.removeWhere((p) => p.name.toLowerCase() == lower);
      await _store?.saveRoom(room);
    });
  }

  Future<SettlementResult> settleRoom({required String code, bool override = false}) async {
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status != RoomStatus.open) {
        throw RoomError(RoomErrorCode.roomAlreadySettled, 'room already settled');
      }

      final result = computeSettlement(room, override: override);
      if (result is SettlementErrorConservation) {
        final absDelta = result.delta.abs();
        throw RoomError(
          RoomErrorCode.conservationFailed,
          'off by $absDelta chips',
          extras: {'delta': absDelta},
        );
      }
      if (result is SettlementErrorNotEnoughPlayers) {
        throw RoomError(
          RoomErrorCode.notEnoughActivePlayers,
          'need at least 2 active players',
        );
      }
      final ok = result as SettlementOk;
      room.settlement = Settlement(
        transfers: ok.transfers,
        adjustmentChips: ok.adjustmentChips,
        netsCents: ok.netsCents,
      );
      room.status = RoomStatus.settled;
      room.settledAt = DateTime.now();
      await _store?.markSettled(room);
      _notifySettled();
      return result;
    });
  }

  Future<void> updateRoomCurrency({
    required String code,
    required CurrencySymbol symbol,
  }) async {
    await _mutex.protect(() async {
      final Room? room = _rooms[code];
      if (room == null) {
        throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
      }
      if (room.status == RoomStatus.settled) {
        await _updateSettledLocked(
          room,
          (r) => r.config = r.config.copyWith(currencySymbol: symbol),
        );
        return;
      }
      room.config = room.config.copyWith(currencySymbol: symbol);
      await _store?.saveRoom(room);
    });
  }

  /// The only way to change a settled game: applies [change], bumps
  /// `revision` and saves. Uses the in-memory instance when [room]'s code maps
  /// to a game with the same id, otherwise [room] itself (a history game that
  /// is only on disk).
  Future<Room> updateSettled(Room room, void Function(Room) change) {
    return _mutex.protect(() => _updateSettledLocked(room, change));
  }

  Future<Room> _updateSettledLocked(
      Room room, void Function(Room) change) async {
    final Room? held = _rooms[room.code];
    final Room target = (held != null && held.id == room.id) ? held : room;
    change(target);
    target.revision += 1;
    await _store?.saveRoom(target);
    _notifySettled();
    return target;
  }

  /// Commits an edited copy of a settled game over the saved one.
  ///
  /// Keeps [original]'s code, createdAt, settledAt and config; takes the
  /// players and settlement from [edited]. A history game may not be in
  /// memory: it is only written to the store then. If the code is held in
  /// memory by a different game (id differs), nothing is written. Bumps the
  /// revision.
  ///
  /// [original] may be a stale copy (History loads its own from disk) while
  /// [updateSettled] keeps changing the in-memory game: the in-memory
  /// revision, config and addToGroup win, so the edit never reuses an
  /// uploaded revision or undoes a later switch/currency change.
  Future<Room> replaceSettled({
    required Room original,
    required Room edited,
  }) async {
    if (edited.settlement == null) {
      throw ArgumentError('edited room must be settled');
    }
    return _mutex.protect(() async {
      final Room? existing = _rooms[original.code];
      if (existing != null && existing.id != original.id) {
        throw RoomError(
          RoomErrorCode.roomNotFound,
          'a different game is using this code',
        );
      }
      final Room result = Room(
        id: original.id,
        revision: max(existing?.revision ?? 0, original.revision),
        code: original.code,
        createdAt: original.createdAt,
        status: RoomStatus.settled,
        config: existing?.config ?? original.config,
        players: edited.players
            .map((p) => Player.fromJson(p.toJson()))
            .toList(),
        settlement: edited.settlement,
        settledAt: original.settledAt,
        addToGroup:
            existing != null ? existing.addToGroup : original.addToGroup,
      );
      if (existing != null) _rooms[original.code] = result;
      // updateSettled's path: bump revision and save (settled rooms leave the
      // active-room pointer alone).
      return _updateSettledLocked(result, (_) {});
    });
  }

  Future<void> removeRoom(String code) async {
    return _mutex.protect(() async {
      final removed = _rooms.remove(code);
      if (removed != null) await _store?.deleteRoom(removed.id);
    });
  }
}
