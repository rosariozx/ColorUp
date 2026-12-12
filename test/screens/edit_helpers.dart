import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/widgets/player_roster_row.dart';

/// On an edit-mode HostScreen: opens [name]'s row menu and Edit numbers.
Future<void> openEditSheet(WidgetTester tester, String name) async {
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
}

Future<void> _saveSheet(WidgetTester tester, String key, String value) async {
  final Finder sheet = find.byType(BottomSheet);
  await tester.enterText(
      find.descendant(of: sheet, matching: find.byKey(Key(key))), value);
  final Finder submit =
      find.descendant(of: sheet, matching: find.byKey(const Key('ynSubmit')));
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

/// Saves [chips] as [name]'s remaining chips from their edit sheet.
Future<void> editChips(WidgetTester tester, String name, int chips) async {
  await openEditSheet(tester, name);
  await _saveSheet(tester, 'ynChips', '$chips');
}

/// Renames [name] to [newName] from their edit sheet.
Future<void> renameInSheet(
    WidgetTester tester, String name, String newName) async {
  await openEditSheet(tester, name);
  await _saveSheet(tester, 'ynName', newName);
}
