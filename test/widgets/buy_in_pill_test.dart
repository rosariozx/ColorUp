import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/theme/app_palette.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/buy_in_pill.dart';
import 'package:colorup/widgets/chip_mark.dart';

Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  testWidgets('count 1 is neutral', (tester) async {
    await pump(tester, const BuyInPill(count: 1));
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(ChipMark), findsOneWidget);
    final palette = AppTheme.light.extension<AppPalette>()!;
    final decorated = tester
        .widgetList<DecoratedBox>(find.descendant(
            of: find.byType(BuyInPill), matching: find.byType(DecoratedBox)))
        .map((d) => d.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.color == palette.surfaceAlt);
    expect(decorated, isNotEmpty);
    expect(tester.widget<Text>(find.text('1')).style!.color, palette.muted);
  });

  testWidgets('count 0 is neutral', (tester) async {
    await pump(tester, const BuyInPill(count: 0));
    expect(find.text('0'), findsOneWidget);
    final palette = AppTheme.light.extension<AppPalette>()!;
    expect(tester.widget<Text>(find.text('0')).style!.color, palette.muted);
  });

  testWidgets('count 2 is accent', (tester) async {
    await pump(tester, const BuyInPill(count: 2));
    expect(tester.widget<Text>(find.text('2')).style!.color,
        AppTheme.light.colorScheme.primary);
  });

  testWidgets('semantics labels', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const BuyInPill(count: 2));
    expect(find.bySemanticsLabel('2 buy-ins'), findsOneWidget);
    await pump(tester, const BuyInPill(count: 1));
    expect(find.bySemanticsLabel('1 buy-in'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('legend shows label and chip', (tester) async {
    await pump(tester, const BuyInsLegend());
    expect(find.text('buy-ins'), findsOneWidget);
    expect(find.byType(ChipMark), findsOneWidget);
  });
}
