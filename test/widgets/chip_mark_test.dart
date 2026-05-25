import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/widgets/chip_mark.dart';

void main() {
  testWidgets('renders at the requested size without error', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: ChipMark(
            size: 64,
            rimColor: Color(0xFF5B5BD6),
            rimAltColor: Color(0xFFC5C9F2),
            faceColor: Color(0xFF5B5BD6),
            cutColor: Color(0xFFFFFFFF),
          ),
        ),
      ),
    ));
    expect(find.byType(ChipMark), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    final size = tester.getSize(find.byType(ChipMark));
    expect(size, const Size(64, 64));
    expect(tester.takeException(), isNull);
  });
}
