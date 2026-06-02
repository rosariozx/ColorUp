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
  final String code;
  final DateTime createdAt;
  RoomStatus status;
  RoomConfig config;
  final List<Player> players;
  Settlement? settlement;
  DateTime? settledAt;

  Room({
    required this.code,
    required this.createdAt,
    required this.status,
    required this.config,
    required this.players,
    this.settlement,
    this.settledAt,
  });

  Map<String, Object?> toJson() => <String, Object?>{
        'version': 1,
        'code': code,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'status': status.name,
        'settledAt': settledAt?.toUtc().toIso8601String(),
        'config': config.toJson(),
        'players': players.map((p) => p.toJson()).toList(),
        'settlement': settlement?.toJson(),
      };

  factory Room.fromJson(Map<String, Object?> j) {
    final room = Room(
      code: j['code'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
      status: RoomStatus.values.firstWhere(
        (s) => s.name == j['status'] as String,
        orElse: () =>
            throw FormatException('Unknown status: ${j['status']}'),
      ),
      settledAt: (j['settledAt'] as String?) == null
          ? null
          : DateTime.parse(j['settledAt'] as String),
      config: RoomConfig.fromJson(j['config'] as Map<String, Object?>),
      players: (j['players'] as List<dynamic>)
          .map((p) => Player.fromJson(p as Map<String, Object?>))
          .toList(),
    );
    final settlementJson = j['settlement'];
    if (settlementJson != null) {
      room.settlement =
          Settlement.fromJson(settlementJson as Map<String, Object?>);
    }
    return room;
  }
}
