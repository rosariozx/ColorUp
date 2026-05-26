import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the host's last create-room settings so a regular host can just
/// tap Create. Lightweight (three keys) — not session history.
class RoomDefaults {
  static const String _kChips = 'colorup.defaults.chipsPerBuyIn';
  static const String _kPrice = 'colorup.defaults.buyInPrice';
  static const String _kEnforce = 'colorup.defaults.enforceHostLocale';

  final SharedPreferences _prefs;
  RoomDefaults(this._prefs);

  int get chipsPerBuyIn => _prefs.getInt(_kChips) ?? 1000;
  double get buyInPrice => _prefs.getDouble(_kPrice) ?? 20;
  bool get enforceHostLocale => _prefs.getBool(_kEnforce) ?? false;

  Future<void> save({
    required int chipsPerBuyIn,
    required double buyInPrice,
    required bool enforceHostLocale,
  }) async {
    await _prefs.setInt(_kChips, chipsPerBuyIn);
    await _prefs.setDouble(_kPrice, buyInPrice);
    await _prefs.setBool(_kEnforce, enforceHostLocale);
  }
}
