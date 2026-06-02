import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/resume_banner.dart';

void main() {
  testWidgets('renders code + meta and fires onTap', (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ResumeBanner(
          code: '1234',
          playerCount: 5,
          onTap: () => taps++,
        ),
      ),
    ));
    expect(find.textContaining('1234'), findsOneWidget);
    expect(find.textContaining('5'), findsOneWidget);
    await tester.tap(find.byType(ResumeBanner));
    expect(taps, 1);
  });
}
