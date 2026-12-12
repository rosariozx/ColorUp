import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/services/game_id.dart';

void main() {
  test('legacyGameId is stable, UUID-shaped, version 5', () {
    final t = DateTime.utc(2026, 5, 30, 14, 32);
    final a = legacyGameId('1234', t);
    expect(a, legacyGameId('1234', t));
    expect(
        a,
        matches(RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });

  test('legacyGameId differs by time and by code', () {
    final t = DateTime.utc(2026, 5, 30, 14, 32);
    expect(legacyGameId('1234', t),
        isNot(legacyGameId('1234', t.add(const Duration(seconds: 1)))));
    expect(legacyGameId('1234', t), isNot(legacyGameId('1235', t)));
  });

  test('legacyGameId ignores timezone of the DateTime', () {
    final utc = DateTime.utc(2026, 5, 30, 14, 32);
    expect(legacyGameId('1234', utc), legacyGameId('1234', utc.toLocal()));
  });
}
