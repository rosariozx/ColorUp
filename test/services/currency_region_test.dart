import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/currency_region.dart';

void main() {
  test('maps country codes to a currency, defaulting to dollar', () {
    expect(currencyForCountryCode('CN'), CurrencySymbol.yuan);
    expect(currencyForCountryCode('GB'), CurrencySymbol.pound);
    expect(currencyForCountryCode('DE'), CurrencySymbol.euro);
    expect(currencyForCountryCode('fr'), CurrencySymbol.euro); // case-insensitive
    expect(currencyForCountryCode('US'), CurrencySymbol.dollar);
    expect(currencyForCountryCode(null), CurrencySymbol.dollar);
    expect(currencyForCountryCode(''), CurrencySymbol.dollar);
  });
}
