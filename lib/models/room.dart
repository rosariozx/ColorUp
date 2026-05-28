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

  static CurrencySymbol fromGlyph(String s) => switch (s) {
        '¥' => CurrencySymbol.yuan,
        '\$' => CurrencySymbol.dollar,
        '€' => CurrencySymbol.euro,
        '£' => CurrencySymbol.pound,
        _ => throw ArgumentError('Unsupported currency: $s'),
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

  Map<String, dynamic> toJson() => {
        'startingAmount': startingAmount,
        'chipsPerUnit': chipsPerUnit,
        'currencySymbol': currencySymbol.glyph,
        if (chipDenominations != null)
          'chipDenominations': chipDenominations!.map((c) => c.toJson()).toList(),
        if (hostLocale != null) 'hostLocale': hostLocale,
      };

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

  Room({
    required this.code,
    required this.createdAt,
    required this.status,
    required this.config,
    required this.players,
    this.settlement,
  });

  Map<String, dynamic> toJson() => {
        'code': code,
        'createdAt': createdAt.toIso8601String(),
        'status': status.name,
        'config': config.toJson(),
        'players': players.map((p) => p.toJson()).toList(),
        if (settlement != null) 'settlement': settlement!.toJson(),
      };
}
