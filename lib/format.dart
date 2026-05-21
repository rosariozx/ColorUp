import 'models/room.dart';

String formatMoney(double amount, CurrencySymbol c) {
  final sign = amount < 0 ? '-' : '';
  return '$sign${c.glyph}${amount.abs().toStringAsFixed(2)}';
}

String formatSigned(double amount, CurrencySymbol c) {
  final sign = amount > 0 ? '+' : amount < 0 ? '-' : '';
  return '$sign${c.glyph}${amount.abs().toStringAsFixed(2)}';
}
