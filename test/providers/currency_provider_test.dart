import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/services/currency_preference.dart';

void main() {
  test('effective falls back to dollar when no override and no country', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      currencyPreferenceProvider.overrideWith(
          () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
      deviceCountryProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    expect(container.read(effectiveCurrencyProvider), CurrencySymbol.dollar);
  });

  test('override wins over device country', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      currencyPreferenceProvider.overrideWith(
          () => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
      deviceCountryProvider.overrideWithValue('CN'),
    ]);
    addTearDown(container.dispose);
    expect(container.read(effectiveCurrencyProvider), CurrencySymbol.yuan);
    await container
        .read(currencyPreferenceProvider.notifier)
        .set(CurrencySymbol.pound);
    expect(container.read(effectiveCurrencyProvider), CurrencySymbol.pound);
  });
}
