import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/your_numbers_form.dart';

const _config = RoomConfig(
  startingAmount: 1000,
  chipsPerUnit: 50,
  currencySymbol: CurrencySymbol.dollar,
);

Future<void> _pump(WidgetTester tester, void Function(String, int, int) onSubmit,
    {bool nameLocked = false,
    String? initialName,
    String? nameLabel,
    List<String> nameSuggestions = const <String>[]}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: YourNumbersForm(
        initialName: initialName,
        nameLocked: nameLocked,
        nameLabel: nameLabel,
        nameSuggestions: nameSuggestions,
        initialBuyIns: 2,
        initialChips: 2800,
        config: _config,
        onSubmit: onSubmit,
      ),
    ),
  ));
}

void main() {
  testWidgets('shows the live net for the initial values', (tester) async {
    await _pump(tester, (_, __, ___) {});
    expect(find.text(r'+$16.00'), findsOneWidget);
  });

  testWidgets('submits the entered name/buyIns/chips', (tester) async {
    String? gotName;
    int? gotBuyIns;
    int? gotChips;
    await _pump(tester, (n, b, c) {
      gotName = n;
      gotBuyIns = b;
      gotChips = c;
    });
    await tester.enterText(find.byKey(const Key('ynName')), 'William');
    await tester.tap(find.byKey(const Key('ynSubmit')));
    await tester.pump();
    expect(gotName, 'William');
    expect(gotBuyIns, 2);
    expect(gotChips, 2800);
  });

  testWidgets('locked name is read-only and prefilled', (tester) async {
    await _pump(tester, (_, __, ___) {}, nameLocked: true, initialName: 'Jake');
    expect(find.text('Jake'), findsOneWidget);
    final TextField field = tester.widget(find.byKey(const Key('ynName')));
    expect(field.enabled, isFalse);
  });

  testWidgets('buy-ins can step down to 0', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: YourNumbersForm(
          config: const RoomConfig(
            startingAmount: 1000,
            chipsPerUnit: 50,
            currencySymbol: CurrencySymbol.dollar,
          ),
          initialBuyIns: 1,
          onSubmit: (_, __, ___) {},
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('stepperMinus')));
    await tester.pump();
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('a name chip fills the name and keeps buy-ins and chips',
      (tester) async {
    (String, int, int)? got;
    await _pump(tester, (n, b, c) => got = (n, b, c),
        nameSuggestions: ['Amy', 'Bob']);
    await tester.tap(find.widgetWithText(ActionChip, 'Bob'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ynSubmit')));
    await tester.pump();
    expect(got, ('Bob', 2, 2800));
  });

  testWidgets('no chips without suggestions or with a locked name',
      (tester) async {
    await _pump(tester, (_, __, ___) {});
    expect(find.byType(ActionChip), findsNothing);
    await _pump(tester, (_, __, ___) {},
        nameLocked: true, initialName: 'Jake', nameSuggestions: ['Amy']);
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('the name label defaults to Your name and can be replaced',
      (tester) async {
    await _pump(tester, (_, __, ___) {});
    expect(find.text('YOUR NAME'), findsOneWidget);
    await _pump(tester, (_, __, ___) {}, nameLabel: 'Name');
    expect(find.text('NAME'), findsOneWidget);
    expect(find.text('YOUR NAME'), findsNothing);
  });
}
