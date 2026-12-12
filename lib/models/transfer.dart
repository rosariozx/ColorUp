class Transfer {
  final String from;
  final String to;
  final double amount;
  const Transfer({required this.from, required this.to, required this.amount});

  Map<String, Object?> toJson() => <String, Object?>{
        'from': from,
        'to': to,
        'amount': amount,
      };

  factory Transfer.fromJson(Map<String, Object?> j) => Transfer(
        from: j['from'] as String,
        to: j['to'] as String,
        amount: (j['amount'] as num).toDouble(),
      );

  @override
  bool operator ==(Object other) =>
      other is Transfer && other.from == from && other.to == to && other.amount == amount;

  @override
  int get hashCode => Object.hash(from, to, amount);

  @override
  String toString() => 'Transfer($from -> $to: $amount)';
}

class Settlement {
  final List<Transfer> transfers;
  final int? adjustmentChips;

  /// Final per-player net in integer cents (player name as in `room.players`),
  /// after mismatch spreading and rounding residual. Sums to 0. Empty when
  /// unknown (legacy room whose nets could not be recomputed).
  final Map<String, int> netsCents;
  const Settlement({
    required this.transfers,
    this.adjustmentChips,
    this.netsCents = const <String, int>{},
  });

  Map<String, Object?> toJson() => <String, Object?>{
        'transfers': transfers.map((t) => t.toJson()).toList(),
        'adjustmentChips': adjustmentChips,
        'netsCents': netsCents,
      };

  factory Settlement.fromJson(Map<String, Object?> j) => Settlement(
        transfers: (j['transfers'] as List<dynamic>)
            .map((t) => Transfer.fromJson(t as Map<String, Object?>))
            .toList(),
        adjustmentChips: j['adjustmentChips'] as int?,
        netsCents: <String, int>{
          for (final e in ((j['netsCents'] as Map<String, Object?>?) ??
                  const <String, Object?>{})
              .entries)
            e.key: (e.value as num).toInt(),
        },
      );
}
