import '../models/room.dart';

/// Euro-zone ISO-3166 alpha-2 country codes (uppercase).
const Set<String> _euroZone = <String>{
  'AT', 'BE', 'HR', 'CY', 'EE', 'FI', 'FR', 'DE', 'GR', 'IE', 'IT', 'LV',
  'LT', 'LU', 'MT', 'NL', 'PT', 'SK', 'SI', 'ES',
};

/// Guesses the room currency from the device region: CN -> yuan, GB -> pound,
/// euro-zone -> euro, everything else -> dollar.
CurrencySymbol currencyForCountryCode(String? countryCode) {
  final String cc = (countryCode ?? '').toUpperCase();
  if (cc == 'CN') return CurrencySymbol.yuan;
  if (cc == 'GB') return CurrencySymbol.pound;
  if (_euroZone.contains(cc)) return CurrencySymbol.euro;
  return CurrencySymbol.dollar;
}
