import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/labeled_field.dart';

void main() {
  testWidgets('AppField shows label, hint, suffix and an inline error',
      (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: AppField(
          label: 'Buy-in price',
          hint: 'What one buy-in costs',
          suffix: '\$',
          errorText: 'Enter a value',
          controller: controller,
          numeric: true,
        ),
      ),
    ));
    expect(find.text('Buy-in price'), findsOneWidget);
    expect(find.text('What one buy-in costs'), findsOneWidget);
    expect(find.text('\$'), findsOneWidget);
    expect(find.text('Enter a value'), findsOneWidget);
  });

  testWidgets('LabeledField alias still constructs', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: LabeledField(label: 'Name', controller: TextEditingController()),
      ),
    ));
    expect(find.text('Name'), findsOneWidget);
  });
}
