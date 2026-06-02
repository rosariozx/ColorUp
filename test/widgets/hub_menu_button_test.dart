import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/hub_menu_button.dart';

void main() {
  testWidgets('primary variant renders label and fires tap', (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: HubMenuButton(
          label: 'Create room',
          variant: HubMenuVariant.primary,
          onTap: () => taps++,
        ),
      ),
    ));
    expect(find.text('Create room'), findsOneWidget);
    await tester.tap(find.byType(HubMenuButton));
    expect(taps, 1);
  });

  testWidgets('disabled variant does not fire tap', (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: HubMenuButton(
          label: 'Join',
          variant: HubMenuVariant.disabled,
          onTap: () => taps++,
        ),
      ),
    ));
    await tester.tap(find.byType(HubMenuButton));
    expect(taps, 0);
  });
}
