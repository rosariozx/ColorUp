import '../services/game_id.dart';
import '../services/settlement.dart';
import 'chip_denomination.dart';
import 'player.dart';
import 'transfer.dart';

enum RoomStatus { open, settled }

enum CurrencySymbol { yuan, dollar, euro, pound }

extension CurrencySymbolX on CurrencySymbol {
  String get glyph => switch (this) {
        CurrencySymbol.yuan => '¥',
        CurrencySymbol.dollar => '\$',
        CurrencySymbol.euro => '€',
        CurrencySymbol.pound => '£',
      };
}

class RoomConfig {
  final int startingAmount;
  final double chipsPerUnit;
  final CurrencySymbol currencySymbol;
  final List<ChipDenomination>? chipDenominations;
  final String? hostLocale;

  const RoomConfig({
    required this.startingAmount,
    required this.chipsPerUnit,
    required this.currencySymbol,
    this.chipDenominations,
    this.hostLocale,
  });

  /// Persistence format for [RoomConfig]. Excludes [chipDenominations] —
  /// legacy UI-only field, not used by the settlement engine.
  Map<String, Object?> toJson() => <String, Object?>{
        'startingAmount': startingAmount,
        'chipsPerUnit': chipsPerUnit,
        'currencySymbol': currencySymbol.name,
        'hostLocale': hostLocale,
      };

  factory RoomConfig.fromJson(Map<String, Object?> j) => RoomConfig(
        startingAmount: j['startingAmount'] as int,
        chipsPerUnit: (j['chipsPerUnit'] as num).toDouble(),
        currencySymbol: CurrencySymbol.values.firstWhere(
          (c) => c.name == j['currencySymbol'] as String,
          orElse: () => throw FormatException(
              'Unknown currencySymbol: ${j['currencySymbol']}'),
        ),
        hostLocale: j['hostLocale'] as String?,
      );

  RoomConfig copyWith({
    int? startingAmount,
    double? chipsPerUnit,
    CurrencySymbol? currencySymbol,
    String? hostLocale,
    List<ChipDenomination>? chipDenominations,
  }) {
    return RoomConfig(
      startingAmount: startingAmount ?? this.startingAmount,
      chipsPerUnit: chipsPerUnit ?? this.chipsPerUnit,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      hostLocale: hostLocale ?? this.hostLocale,
      chipDenominations: chipDenominations ?? this.chipDenominations,
    );
  }
}

class Room {
  /// Permanent game id (UUID). Rooms stored before ids existed get
  /// [legacyGameId].
  final String id;
  int revision;
  final String code;
  final DateTime createdAt;
  RoomStatus status;
  RoomConfig config;
  final List<Player> players;
  Settlement? settlement;
  DateTime? settledAt;

  /// Whether this game is shared with the joined group. Null = default
  /// (on for games settled after joining).
  bool? addToGroup;

  Room({
    String? id,
    this.revision = 0,
    required this.code,
    required this.createdAt,
    required this.status,
    required this.config,
    required this.players,
    this.settlement,
    this.settledAt,
    this.addToGroup,
  }) : id = id ?? legacyGameId(code, createdAt);

  Map<String, Object?> toJson() => <String, Object?>{
        'version': 1,
        'id': id,
        'revision': revision,
        'code': code,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'status': status.name,
        'settledAt': settledAt?.toUtc().toIso8601String(),
        'config': config.toJson(),
        'players': players.map((p) => p.toJson()).toList(),
        'settlement': settlement?.toJson(),
        if (addToGroup != null) 'addToGroup': addToGroup,
      };

  factory Room.fromJson(Map<String, Object?> j) {
    final code = j['code'] as String;
    final createdAt = DateTime.parse(j['createdAt'] as String);
    final room = Room(
      id: j['id'] as String? ?? legacyGameId(code, createdAt),
      revision: (j['revision'] as num?)?.toInt() ?? 0,
      code: code,
      createdAt: createdAt,
      status: RoomStatus.values.firstWhere(
        (s) => s.name == j['status'] as String,
        orElse: () =>
            throw FormatException('Unknown status: ${j['status']}'),
      ),
      settledAt: (j['settledAt'] as String?) == null
          ? null
          : DateTime.parse(j['settledAt'] as String),
      addToGroup: j['addToGroup'] as bool?,
      config: RoomConfig.fromJson(j['config'] as Map<String, Object?>),
      players: (j['players'] as List<dynamic>)
          .map((p) => Player.fromJson(p as Map<String, Object?>))
          .toList(),
    );
    final settlementJson = j['settlement'];
    if (settlementJson != null) {
      final stored =
          Settlement.fromJson(settlementJson as Map<String, Object?>);
      room.settlement = stored.netsCents.isNotEmpty
          ? stored
          : _withRecomputedNets(room, stored);
    }
    return room;
  }

  /// Legacy settled room without stored nets: recompute them. If the
  /// settlement no longer computes, leave the nets empty rather than throw.
  static Settlement _withRecomputedNets(Room room, Settlement stored) {
    final result =
        computeSettlement(room, override: stored.adjustmentChips != null);
    if (result is! SettlementOk) return stored;
    return Settlement(
      transfers: stored.transfers,
      adjustmentChips: stored.adjustmentChips,
      netsCents: result.netsCents,
    );
  }
}
