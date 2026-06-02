import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/calendar_tile.dart';

void main() {
  testWidgets('renders month + day for the given date', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: CalendarTile(date: DateTime(2026, 5, 30))),
    ));
    expect(find.text('MAY'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
  });

  testWidgets('is a 54×54 square', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(child: CalendarTile(date: DateTime(2026, 5, 30))),
      ),
    ));
    final size = tester.getSize(find.byType(CalendarTile));
    expect(size.width, 54);
    expect(size.height, 54);
  });
}
