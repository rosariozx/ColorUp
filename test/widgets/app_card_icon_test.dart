import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/app_card.dart';
import 'package:colorup/widgets/app_icon_button.dart';

void main() {
  testWidgets('AppCard shows its child', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(body: AppCard(child: Text('hi'))),
    ));
    expect(find.text('hi'), findsOneWidget);
  });

  testWidgets('AppIconButton fires onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: AppIconButton(child: const Text('\$'), onPressed: () => taps++),
      ),
    ));
    await tester.tap(find.text('\$'));
    expect(taps, 1);
  });
}
