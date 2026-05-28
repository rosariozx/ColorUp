import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/result_view.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/standing_row.dart';

void main() {
  testWidgets('shows net and expands to who-pays-whom on tap', (tester) async {
    const card = ResultCardData(
      name: 'Jake',
      netMoney: -20,
      paying: <Transfer>[Transfer(from: 'Jake', to: 'William', amount: 16)],
      receiving: <Transfer>[],
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: StandingRow(
          rank: 5,
          card: card,
          symbol: CurrencySymbol.dollar,
          maxAbsNet: 20,
        ),
      ),
    ));
    expect(find.text('Jake'), findsOneWidget);
    expect(find.text(r'-$20.00'), findsOneWidget);
    expect(find.textContaining('William'), findsNothing);
    await tester.tap(find.byKey(const Key('standingHeader')));
    await tester.pumpAndSettle();
    expect(find.textContaining('William'), findsOneWidget);
  });
}
