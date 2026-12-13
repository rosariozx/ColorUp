import 'package:colorup/screens/owner/player_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the server colour; rejects malformed values', () {
    expect(parsePlayerColor('#0E9F9B'), const Color(0xFF0E9F9B));
    expect(parsePlayerColor('#0e9f9b'), const Color(0xFF0E9F9B));
    expect(parsePlayerColor('0E9F9B'), isNull);
    expect(parsePlayerColor('#12345'), isNull);
    expect(parsePlayerColor(null), isNull);
    expect(parsePlayerColor(42), isNull);
  });

  test('player colour: server value wins, else a stable palette pick', () {
    expect(playerColor(<String, Object?>{'name': 'Ann', 'color': '#DB2777'}),
        const Color(0xFFDB2777));
    final Color a = playerColor(<String, Object?>{'name': 'Ann'});
    expect(kPlayerPalette, contains(a));
    expect(playerColor(<String, Object?>{'name': ' ann '}), a);
  });

  test('fallback spreads names over the whole palette, not one colour', () {
    final Set<Color> used = <Color>{
      for (final String n in <String>[
        'Alice', 'Bob', 'Cy', 'Dee', 'Eve', 'Fay', 'Gus', 'Hal', 'Ivy', 'Jo',
        'Kim', 'Leo', 'Max', 'Nia', 'Oz', 'Pia',
      ])
        fallbackPlayerColor(n),
    };
    expect(used.length, greaterThanOrEqualTo(5));
  });

  testWidgets('avatar draws the given colour', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: PlayerAvatar('Ann', color: Color(0xFF0E9F9B)))));
    final CircleAvatar c = tester.widget(find.byType(CircleAvatar));
    expect(c.backgroundColor, const Color(0xFF0E9F9B).withValues(alpha: 0.16));
    final Text t = tester.widget(find.text('A'));
    expect(t.style?.color, const Color(0xFF0E9F9B));
  });
}
