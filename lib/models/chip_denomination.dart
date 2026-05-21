class ChipDenomination {
  final String label;
  final int value;
  final String? color;
  const ChipDenomination({required this.label, required this.value, this.color});

  Map<String, dynamic> toJson() => {
        'label': label,
        'value': value,
        if (color != null) 'color': color,
      };

  factory ChipDenomination.fromJson(Map<String, dynamic> j) => ChipDenomination(
        label: j['label'] as String,
        value: j['value'] as int,
        color: j['color'] as String?,
      );
}
