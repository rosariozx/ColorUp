import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/group_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child)));

Color? _pillBackground(WidgetTester tester, String label) {
  final ButtonStyleButton b = tester.widget<ButtonStyleButton>(find.ancestor(
      of: find.text(label), matching: find.bySubtype<ButtonStyleButton>()));
  return b.style?.backgroundColor?.resolve(<WidgetState>{});
}

void main() {
  testWidgets('pill kinds have distinct backgrounds and fire onPressed',
      (tester) async {
    int taps = 0;
    await _pump(
        tester,
        Column(children: <Widget>[
          PillButton(label: 'Tint', onPressed: () => taps++),
          PillButton(
              label: 'Fill', kind: PillKind.filled, onPressed: () => taps++),
          PillButton(
              label: 'Danger', kind: PillKind.danger, onPressed: () => taps++),
        ]));
    final Set<Color?> bgs = <Color?>{
      _pillBackground(tester, 'Tint'),
      _pillBackground(tester, 'Fill'),
      _pillBackground(tester, 'Danger'),
    };
    expect(bgs.length, 3);
    expect(bgs, isNot(contains(null)));
    await tester.tap(find.text('Tint'));
    await tester.tap(find.text('Fill'));
    await tester.tap(find.text('Danger'));
    expect(taps, 3);
    expect(tester.getSize(find.byType(PillButton).first).height,
        greaterThanOrEqualTo(36));
  });

  testWidgets('NavRow shows a chevron, subtitle, trailing text; onTap fires',
      (tester) async {
    int taps = 0;
    await _pump(
        tester,
        GroupCard(children: <Widget>[
          NavRow(
              title: 'Players',
              subtitle: 'Merge and hide',
              trailingText: '12',
              onTap: () => taps++),
          NavRow(title: 'Games', onTap: () {}),
        ]));
    expect(find.text('›'), findsNWidgets(2));
    expect(find.text('Merge and hide'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
    await tester.tap(find.text('Merge and hide'));
    expect(taps, 1);
  });

  testWidgets('labels and info text are plain, untappable text',
      (tester) async {
    await _pump(
        tester,
        const Column(children: <Widget>[
          SectionLabel('Manage'),
          InfoText('Some note'),
        ]));
    expect(find.text('Manage'), findsOneWidget);
    expect(find.text('Some note'), findsOneWidget);
    expect(find.byType(InkWell), findsNothing);
    expect(find.byType(GestureDetector), findsNothing);
  });

  testWidgets('ActionRow shows title, subtitle and trailing widget',
      (tester) async {
    await _pump(
        tester,
        GroupCard(children: <Widget>[
          ActionRow(
              title: 'Reset join link',
              subtitle: 'Hosts must paste the new link',
              trailing: PillButton(
                  label: 'Reset', kind: PillKind.danger, onPressed: () {})),
        ]));
    expect(find.text('Reset join link'), findsOneWidget);
    expect(find.text('Hosts must paste the new link'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
  });

  testWidgets('NavRow leading widget and title colour', (tester) async {
    await _pump(
        tester,
        NavRow(
          title: 'Remove',
          titleColor: const Color(0xFFCC0000),
          leading: const Text('L'),
          onTap: () {},
        ));
    expect(find.text('L'), findsOneWidget);
    expect(tester.widget<Text>(find.text('Remove')).style?.color,
        const Color(0xFFCC0000));
    expect(tester.getTopLeft(find.text('L')).dx,
        lessThan(tester.getTopLeft(find.text('Remove')).dx));
  });

  testWidgets('ActionRow tag is an inline chip after the title',
      (tester) async {
    await _pump(
        tester,
        ActionRow(
            title: 'Zed',
            tag: 'Removed',
            trailing: PillButton(label: 'Show', onPressed: () {})));
    final Rect title = tester.getRect(find.text('Zed'));
    final Rect tag = tester.getRect(find.text('Removed'));
    expect(tag.left, greaterThan(title.right));
    expect((tag.center.dy - title.center.dy).abs(), lessThan(4));
    final double size =
        tester.widget<Text>(find.text('Removed')).style!.fontSize!;
    expect(size, inInclusiveRange(12, 13));
    final DecoratedBox chip = tester.widget<DecoratedBox>(find
        .ancestor(of: find.text('Removed'), matching: find.byType(DecoratedBox))
        .first);
    final BoxDecoration d = chip.decoration as BoxDecoration;
    expect(d.borderRadius, BorderRadius.circular(6));
    expect(d.color, isNotNull);
  });
}
