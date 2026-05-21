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
}

class Settlement {
  final List<Transfer> transfers;
  final String? adjustmentNote;
  const Settlement({required this.transfers, this.adjustmentNote});

  Map<String, dynamic> toJson() => {
        'transfers': transfers.map((t) => t.toJson()).toList(),
        if (adjustmentNote != null) 'adjustmentNote': adjustmentNote,
      };
}
