import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/stepper_field.dart';

void main() {
  testWidgets('+ and − change the value within bounds', (tester) async {
    int value = 1;
    await tester.pumpWidget(StatefulBuilder(builder: (context, setState) {
      return MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StepperField(
            value: value,
            min: 1,
            max: 3,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      );
    }));

    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('stepperPlus')));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('stepperMinus')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('stepperMinus')));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });
}
