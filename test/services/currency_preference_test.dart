import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/currency_preference.dart';

void main() {
  test('round-trips an override; null clears it (Auto)', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final p = CurrencyPreference(prefs);
    expect(p.override, isNull);
    await p.set(CurrencySymbol.yuan);
    expect(CurrencyPreference(prefs).override, CurrencySymbol.yuan);
    await p.set(null);
    expect(CurrencyPreference(prefs).override, isNull);
  });

  test('survives unknown stored values gracefully', () async {
    SharedPreferences.setMockInitialValues({'colorup.pref.currency': 'gibberish'});
    final prefs = await SharedPreferences.getInstance();
    expect(CurrencyPreference(prefs).override, isNull);
  });
}
