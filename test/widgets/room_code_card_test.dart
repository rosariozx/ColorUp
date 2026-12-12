import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/room_code_card.dart';

void main() {
  testWidgets('shows label, code and config, and fires Show QR',
      (tester) async {
    var shown = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: RoomCodeCard(
          code: '6586',
          configLabel: r'1000 chips · $20 buy-in',
          onShowQr: () => shown++,
        ),
      ),
    ));
    expect(find.text('ROOM'), findsOneWidget);
    expect(find.text('6586'), findsOneWidget);
    expect(find.text(r'1000 chips · $20 buy-in'), findsOneWidget);
    expect(find.text('Show QR'), findsOneWidget);
    await tester.tap(find.byKey(const Key('showQr')));
    expect(shown, 1);
  });
}
