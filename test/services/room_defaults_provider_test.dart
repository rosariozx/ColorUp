import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/services/room_defaults.dart';

void main() {
  test('roomDefaultsProvider exposes a RoomDefaults when overridden', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
    ]);
    addTearDown(container.dispose);
    expect(container.read(roomDefaultsProvider).chipsPerBuyIn, 1000);
  });
}
