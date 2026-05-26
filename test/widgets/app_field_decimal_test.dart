import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/labeled_field.dart';

void main() {
  testWidgets('decimal field allows a dot and shows a prefix', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: AppField(
          label: 'Buy-in price',
          controller: controller,
          decimal: true,
          prefix: '\$',
        ),
      ),
    ));
    expect(find.text('\$'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '20.50');
    expect(controller.text, '20.50');
  });
}
