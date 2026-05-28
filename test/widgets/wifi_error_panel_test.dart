import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/wifi_error_panel.dart';

void main() {
  testWidgets('shows message and fires Retry', (tester) async {
    var retries = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: WifiErrorPanel(
          message: 'No Wi-Fi connection.',
          onRetry: () => retries++,
        ),
      ),
    ));
    expect(find.text('No Wi-Fi connection.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('wifiRetry')));
    expect(retries, 1);
  });
}
