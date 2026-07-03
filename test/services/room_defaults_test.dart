import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/services/room_defaults.dart';

void main() {
  test('round-trips chips/price/enforceLocale with sane fallbacks', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final defaults = RoomDefaults(prefs);

    expect(defaults.chipsPerBuyIn, 1000);
    expect(defaults.buyInPrice, 20);
    expect(defaults.enforceHostLocale, false);

    await defaults.save(chipsPerBuyIn: 1500, buyInPrice: 25, enforceHostLocale: true);

    final reloaded = RoomDefaults(prefs);
    expect(reloaded.chipsPerBuyIn, 1500);
    expect(reloaded.buyInPrice, 25);
    expect(reloaded.enforceHostLocale, true);
  });

  test('hostName round-trips and defaults to empty', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final defaults = RoomDefaults(prefs);
    expect(defaults.hostName, '');
    await defaults.saveHostName('William');
    expect(RoomDefaults(prefs).hostName, 'William');
  });
}
