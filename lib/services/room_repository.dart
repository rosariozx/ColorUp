import 'dart:math';
import 'package:mutex/mutex.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../models/transfer.dart';
import 'room_code.dart';
import 'settlement.dart';

class RoomError implements Exception {
  final String message;
  RoomError(this.message);
  @override
  String toString() => 'RoomError: $message';
}

class RoomRepository {
  final Map<String, Room> _rooms = {};
  final Mutex _mutex = Mutex();
  final Random _rng;

  RoomRepository({Random? rng}) : _rng = rng ?? Random();

  /// Read-only snapshot. Safe to call from UI without acquiring the lock —
  /// reads of references are atomic in Dart's single-threaded isolate model
  /// and the UI only ever needs an eventually-consistent view.
  Room? snapshot(String code) => _rooms[code];

  Future<String> createRoom({
    required int startingAmount,
    required int chipsPerUnit,
    required CurrencySymbol currencySymbol,
    List<dynamic>? chipDenominations,
  }) async {
    if (startingAmount < 1) throw ArgumentError('startingAmount must be ≥1');
    if (chipsPerUnit < 1) throw ArgumentError('chipsPerUnit must be ≥1');

    return _mutex.protect(() async {
      for (var attempt = 0; attempt < 10; attempt++) {
        final code = generateRoomCode(_rng);
        if (_rooms.containsKey(code)) continue;
        _rooms[code] = Room(
          code: code,
          createdAt: DateTime.now(),
          status: RoomStatus.open,
          config: RoomConfig(
            startingAmount: startingAmount,
            chipsPerUnit: chipsPerUnit,
            currencySymbol: currencySymbol,
          ),
          players: [],
        );
        return code;
      }
      throw RoomError('could not generate a unique code');
    });
  }

  Future<void> joinRoom({required String code, required String name}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 24) {
      throw RoomError('name must be 1–24 characters');
    }
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) throw RoomError('room not found');
      if (room.status != RoomStatus.open) throw RoomError('room is closed');
      final lower = trimmed.toLowerCase();
      if (room.players.any((p) => p.name.toLowerCase() == lower)) {
        throw RoomError('name taken');
      }
      room.players.add(Player(name: trimmed, joinedAt: DateTime.now()));
    });
  }

  Future<void> submitPlayer({
    required String code,
    required String name,
    required int buyInCount,
    required int remainingChips,
  }) async {
    if (buyInCount < 1) throw RoomError('buy-in count must be ≥1');
    if (remainingChips < 0) throw RoomError('remaining chips must be ≥0');
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) throw RoomError('room not found');
      if (room.status != RoomStatus.open) throw RoomError('room is closed');
      final lower = name.toLowerCase();
      final player = room.players.firstWhere(
        (p) => p.name.toLowerCase() == lower,
        orElse: () => throw RoomError('player not in room'),
      );
      player.submission = PlayerSubmission(
        buyInCount: buyInCount,
        remainingChips: remainingChips,
        submittedAt: DateTime.now(),
      );
    });
  }

  Future<void> markAbsent({required String code, required String name}) async {
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) throw RoomError('room not found');
      if (room.status != RoomStatus.open) throw RoomError('room is closed');
      final lower = name.toLowerCase();
      final player = room.players.firstWhere(
        (p) => p.name.toLowerCase() == lower,
        orElse: () => throw RoomError('player not in room'),
      );
      player.submission = PlayerSubmission(
        buyInCount: 0,
        remainingChips: 0,
        submittedAt: DateTime.now(),
        markedAbsent: true,
      );
    });
  }

  Future<SettlementResult> settleRoom({required String code, bool override = false}) async {
    return _mutex.protect(() async {
      final room = _rooms[code];
      if (room == null) throw RoomError('room not found');
      if (room.status != RoomStatus.open) throw RoomError('room already settled');

      final result = computeSettlement(room, override: override);
      if (result is SettlementErrorConservation) {
        throw RoomError('off by ${result.delta.abs()} chips');
      }
      if (result is SettlementErrorNotEnoughPlayers) {
        throw RoomError('need at least 2 active players');
      }
      final ok = result as SettlementOk;
      room.settlement = Settlement(
        transfers: ok.transfers,
        adjustmentNote: ok.adjustmentNote,
      );
      room.status = RoomStatus.settled;
      return result;
    });
  }
}
