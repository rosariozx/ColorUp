import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/create_room_inputs.dart';

void main() {
  test('deriveChipsPerUnit divides chips by price, null on bad input', () {
    expect(deriveChipsPerUnit(1000, 20), 50);
    expect(deriveChipsPerUnit(1000, 30), closeTo(33.333, 0.001));
    expect(deriveChipsPerUnit(0, 20), isNull);
    expect(deriveChipsPerUnit(1000, 0), isNull);
  });

  test('formatRate shows a clean int, or the approx marker for non-whole', () {
    expect(formatRate(50, CurrencySymbol.dollar), '50 chips = \$1');
    expect(formatRate(33.333, CurrencySymbol.dollar), '≈ 33 chips = \$1');
    expect(formatRate(50, CurrencySymbol.yuan), '50 chips = ¥1');
  });
}
