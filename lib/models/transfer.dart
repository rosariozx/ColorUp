class Transfer {
  final String from;
  final String to;
  final double amount;
  const Transfer({required this.from, required this.to, required this.amount});

  Map<String, dynamic> toJson() => {'from': from, 'to': to, 'amount': amount};
  factory Transfer.fromJson(Map<String, dynamic> j) => Transfer(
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
  const Settlement({required this.transfers, this.adjustmentChips});

  Map<String, dynamic> toJson() => {
        'transfers': transfers.map((t) => t.toJson()).toList(),
        if (adjustmentChips != null) 'adjustmentChips': adjustmentChips,
      };
}
