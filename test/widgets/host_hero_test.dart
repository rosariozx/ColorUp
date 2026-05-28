import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/host_hero.dart';

void main() {
  testWidgets('shows code + config pill and fires copy/share', (tester) async {
    var copied = 0;
    var shared = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: HostHero(
          code: '6586',
          joinUrl: 'http://192.168.1.5:8080/r/6586',
          configLabel: '1000 chips · \$20 buy-in',
          onCopy: () => copied++,
          onShare: () => shared++,
        ),
      ),
    ));
    expect(find.text('6586'), findsOneWidget);
    expect(find.text('1000 chips · \$20 buy-in'), findsOneWidget);
    await tester.tap(find.byKey(const Key('heroCopy')));
    await tester.tap(find.byKey(const Key('heroShare')));
    expect(copied, 1);
    expect(shared, 1);
  });
}
