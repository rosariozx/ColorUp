import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/widgets/player_roster_row.dart';

/// On an edit-mode HostScreen: opens [name]'s row menu, Edit numbers, and
/// saves [chips] as their remaining chips.
Future<void> editChips(WidgetTester tester, String name, int chips) async {
  final Finder label = find.text(name);
  await tester.scrollUntilVisible(label, 200,
      scrollable: find.byType(Scrollable).first);
  final Finder row = find.ancestor(
      of: label,
      matching: find.byType(PlayerRosterRow));
  await tester.tap(
      find.descendant(of: row, matching: find.byKey(const Key('rowMenu'))));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Edit numbers'));
  await tester.pumpAndSettle();
  final Finder sheet = find.byType(BottomSheet);
  await tester.enterText(
      find.descendant(of: sheet, matching: find.byKey(const Key('ynChips'))),
      '$chips');
  await tester.tap(
      find.descendant(of: sheet, matching: find.byKey(const Key('ynSubmit'))));
  await tester.pumpAndSettle();
}
