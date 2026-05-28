import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/room.dart';
import '../services/currency_preference.dart';
import '../services/currency_region.dart';

/// The device's ISO country code. Overridden in main() from
/// `ui.PlatformDispatcher.instance.locale.countryCode`.
final deviceCountryProvider = Provider<String?>((ref) {
  throw UnimplementedError('deviceCountryProvider must be overridden in main()');
});

class CurrencyPreferenceNotifier extends Notifier<CurrencySymbol?> {
  final CurrencyPreference _store;
  CurrencyPreferenceNotifier(this._store);
  @override
  CurrencySymbol? build() => _store.override;

  Future<void> set(CurrencySymbol? value) async {
    await _store.set(value);
    state = value;
  }
}

/// Exposes the persisted override (null = Auto). Overridden in main().
final currencyPreferenceProvider =
    NotifierProvider<CurrencyPreferenceNotifier, CurrencySymbol?>(() {
  throw UnimplementedError('currencyPreferenceProvider must be overridden in main()');
});

/// The currency the app should use right now: explicit override, or
/// auto-detected from the device region.
final effectiveCurrencyProvider = Provider<CurrencySymbol>((ref) {
  final CurrencySymbol? override = ref.watch(currencyPreferenceProvider);
  if (override != null) return override;
  return currencyForCountryCode(ref.watch(deviceCountryProvider));
});
