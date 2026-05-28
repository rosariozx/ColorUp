import 'package:shared_preferences/shared_preferences.dart';
import '../models/room.dart';

/// Persists the host's currency choice. Null means "Auto" (use the
/// device-region default). Stored as the [CurrencySymbol.name].
class CurrencyPreference {
  static const String _key = 'colorup.pref.currency';

  final SharedPreferences _prefs;
  CurrencyPreference(this._prefs);

  CurrencySymbol? get override {
    final String? raw = _prefs.getString(_key);
    if (raw == null) return null;
    for (final CurrencySymbol s in CurrencySymbol.values) {
      if (s.name == raw) return s;
    }
    return null;
  }

  Future<void> set(CurrencySymbol? value) async {
    if (value == null) {
      await _prefs.remove(_key);
    } else {
      await _prefs.setString(_key, value.name);
    }
  }
}
