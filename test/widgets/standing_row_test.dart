import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/result_view.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/buy_in_pill.dart';
import 'package:colorup/widgets/standing_row.dart';

void main() {
  testWidgets('shows net and expands to who-pays-whom on tap', (tester) async {
    const card = ResultCardData(
      name: 'Jake',
      netMoney: -20,
      buyInCount: 2,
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
    expect(find.byType(BuyInPill), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.textContaining('William'), findsNothing);
    await tester.tap(find.byKey(const Key('standingHeader')));
    await tester.pumpAndSettle();
    expect(find.textContaining('William'), findsOneWidget);
  });

  testWidgets('long name ellipsizes without overflow in 320px', (tester) async {
    final card = ResultCardData(
      name: 'A' * 40,
      netMoney: -1234.5,
      buyInCount: 12,
      paying: const <Transfer>[],
      receiving: const <Transfer>[],
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SizedBox(
          width: 320,
          child: StandingRow(
            rank: 1,
            card: card,
            symbol: CurrencySymbol.dollar,
            maxAbsNet: 2000,
          ),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.byType(BuyInPill), findsOneWidget);
  });

  // Regression: a Flexible name next to a Spacer only got half the free width,
  // so names that fit were still ellipsized.
  testWidgets('a name that fits is not ellipsized', (tester) async {
    const card = ResultCardData(
      name: 'Christopher Wallace',
      netMoney: -20,
      buyInCount: 3,
      paying: <Transfer>[],
      receiving: <Transfer>[],
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(
        body: SizedBox(
          width: 560,
          child: StandingRow(
            rank: 1,
            card: card,
            symbol: CurrencySymbol.dollar,
            maxAbsNet: 20,
          ),
        ),
      ),
    ));
    final RenderParagraph name =
        tester.renderObject<RenderParagraph>(find.text('Christopher Wallace'));
    expect(name.didExceedMaxLines, isFalse);
  });
}
