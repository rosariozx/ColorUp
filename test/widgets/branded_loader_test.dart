import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/branded_loader.dart';
import 'package:colorup/widgets/chip_mark.dart';

void main() {
  testWidgets('renders chip + first message and cycles to next', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: BrandedLoader(
          messages: <String>['Starting server…', 'Finding Wi-Fi…'],
          interval: Duration(milliseconds: 200),
        ),
      ),
    ));
    expect(find.byType(ChipMark), findsOneWidget);
    expect(find.text('Starting server…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Finding Wi-Fi…'), findsOneWidget);
  });
}
