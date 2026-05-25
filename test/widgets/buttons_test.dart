import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/primary_button.dart';
import 'package:colorup/widgets/secondary_button.dart';

void main() {
  testWidgets('primary button fires onPressed and disables when null',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: PrimaryButton(label: 'Go', onPressed: () => taps++),
      ),
    ));
    await tester.tap(find.text('Go'));
    expect(taps, 1);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: PrimaryButton(label: 'Off', onPressed: null),
      ),
    ));
    final FilledButton btn = tester.widget(find.byType(FilledButton));
    expect(btn.onPressed, isNull);
  });

  testWidgets('secondary button renders an outlined button', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SecondaryButton(label: 'Copy', onPressed: () {}),
      ),
    ));
    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
  });
}
