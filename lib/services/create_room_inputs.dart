import '../models/room.dart';

/// chips / price, or null when either is non-positive.
double? deriveChipsPerUnit(int chipsPerBuyIn, double buyInPrice) {
  if (chipsPerBuyIn <= 0 || buyInPrice <= 0) return null;
  return chipsPerBuyIn / buyInPrice;
}

/// "50 chips = \$1", or "≈ 33 chips = \$1" when the rate isn't a whole number.
String formatRate(double chipsPerUnit, CurrencySymbol symbol) {
  final int rounded = chipsPerUnit.round();
  final bool whole = (chipsPerUnit - rounded).abs() < 0.0001;
  final String prefix = whole ? '' : '≈ ';
  return '$prefix$rounded chips = ${symbol.glyph}1';
}
