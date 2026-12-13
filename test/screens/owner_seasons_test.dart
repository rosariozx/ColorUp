import 'dart:async';
import 'dart:convert';

import 'package:colorup/screens/owner/owner_seasons_screen.dart';
import 'package:colorup/widgets/group_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '_group_test_env.dart';

void main() {
  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(PillButton, 'New season'));
    await tester.pumpAndSettle();
  }

  testWidgets('lists only manual seasons', (tester) async {
    await pumpOwner(tester, const OwnerSeasonsScreen());
    expect(find.text('Spring'), findsOneWidget);
    expect(find.text('2026'), findsNothing);
    expect(find.byKey(const ValueKey<String>('del-season-m3')), findsOneWidget);
  });

  testWidgets('delete season confirms', (tester) async {
    final env = await pumpOwner(tester, const OwnerSeasonsScreen());
    expect(
        tester
            .widget<PillButton>(
                find.byKey(const ValueKey<String>('del-season-m3')))
            .kind,
        PillKind.danger);
    await tester.tap(find.byKey(const ValueKey<String>('del-season-m3')));
    await tester.pumpAndSettle();
    expect(env.calls, isNot(contains('DELETE /seasons/m3')));
    await confirmDialog(tester, 'Delete season');
    expect(env.calls, contains('DELETE /seasons/m3'));
  });

  testWidgets('delete season keeps it when the call fails', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.failing['DELETE /seasons/m3'] = 500;
    await pumpOwner(tester, const OwnerSeasonsScreen(), env: env);
    await tester.tap(find.byKey(const ValueKey<String>('del-season-m3')));
    await tester.pumpAndSettle();
    await confirmDialog(tester, 'Delete season');
    expect(find.text(groupFailText), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('del-season-m3')), findsOneWidget);
  });

  testWidgets('load failure shows a banner with retry', (tester) async {
    final env = await groupTestEnv(owner: true);
    env.throwing.add('GET /stats');
    await pumpOwner(tester, const OwnerSeasonsScreen(), env: env);
    expect(find.byKey(const ValueKey<String>('retry-load')), findsOneWidget);
    env.throwing.clear();
    await tester.tap(find.byKey(const ValueKey<String>('retry-load')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('retry-load')), findsNothing);
    expect(find.text('Spring'), findsOneWidget);
  });

  testWidgets('Preview in the sheet is disabled until a name is entered',
      (tester) async {
    await pumpOwner(tester, const OwnerSeasonsScreen());
    await openSheet(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    PillButton preview() =>
        tester.widget<PillButton>(find.widgetWithText(PillButton, 'Preview'));
    expect(preview().onPressed, isNull);
    await tester.enterText(
        find.byKey(const ValueKey<String>('season-name')), '  ');
    await tester.pump();
    expect(preview().onPressed, isNull);
    await tester.enterText(
        find.byKey(const ValueKey<String>('season-name')), 'W');
    await tester.pump();
    expect(preview().onPressed, isNotNull);
  });

  testWidgets('start season previews then confirms and closes the sheet',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerSeasonsScreen());
    await openSheet(tester);
    expect(find.textContaining('Starts on'), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey<String>('season-name')), 'Winter');
    await tester.pump();
    await tester.tap(find.widgetWithText(PillButton, 'Preview'));
    await tester.pumpAndSettle();
    expect(find.text('Games that move to this season'), findsOneWidget);
    expect(find.text('2026-12-01'), findsWidgets);
    expect(
        env.requests.where((r) => r.url.path.endsWith('/seasons')).length, 1);
    await confirmDialog(tester, 'Start season');
    final posts =
        env.requests.where((r) => r.url.path.endsWith('/seasons')).toList();
    expect(posts.length, 2);
    expect(jsonDecode(posts.last.body)['name'], 'Winter');
    expect(posts.last.url.queryParameters['preview'], isNull);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('cancelling the preview keeps the sheet and adds nothing',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerSeasonsScreen());
    await openSheet(tester);
    await tester.enterText(
        find.byKey(const ValueKey<String>('season-name')), 'Winter');
    await tester.pump();
    await tester.tap(find.widgetWithText(PillButton, 'Preview'));
    await tester.pumpAndSettle();
    await confirmDialog(tester, 'Cancel');
    expect(
        env.requests.where((r) => r.url.path.endsWith('/seasons')).length, 1);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('preview failure shows a message and keeps the sheet',
      (tester) async {
    final env = await groupTestEnv(owner: true);
    env.failing['POST /seasons'] = 500;
    await pumpOwner(tester, const OwnerSeasonsScreen(), env: env);
    await openSheet(tester);
    await tester.enterText(
        find.byKey(const ValueKey<String>('season-name')), 'Winter');
    await tester.pump();
    await tester.tap(find.widgetWithText(PillButton, 'Preview'));
    await tester.pumpAndSettle();
    expect(find.text(groupFailText), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('closing the sheet during the preview request opens no dialog',
      (tester) async {
    final env = await pumpOwner(tester, const OwnerSeasonsScreen());
    await openSheet(tester);
    await tester.enterText(
        find.byKey(const ValueKey<String>('season-name')), 'Winter');
    await tester.pump();
    final hold = env.holds['POST /seasons'] = Completer<void>();
    await tester.tap(find.widgetWithText(PillButton, 'Preview'));
    await tester.pump();
    Navigator.of(
            tester.element(find.byKey(const ValueKey<String>('season-name'))))
        .pop();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    hold.complete();
    await tester.pumpAndSettle();
    expect(find.text('Games that move to this season'), findsNothing);
    expect(
        env.requests.where((r) => r.url.path.endsWith('/seasons')).length, 1);
  });
}
