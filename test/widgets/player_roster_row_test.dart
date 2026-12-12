import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/buy_in_pill.dart';
import 'package:colorup/widgets/player_roster_row.dart';

void main() {
  testWidgets('host row shows the Host badge', (tester) async {
    final player = Player(name: 'William', joinedAt: DateTime.utc(2026, 5, 30));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: PlayerRosterRow(
          player: player,
          config: const RoomConfig(
              startingAmount: 1000,
              chipsPerUnit: 50,
              currencySymbol: CurrencySymbol.dollar),
          isHost: true,
          onEdit: () {},
          onRemove: () {},
        ),
      ),
    ));
    expect(find.text('Host'), findsOneWidget);
  });

  Future<void> pumpRow(
    WidgetTester tester, {
    String name = 'Jake',
    PlayerSubmission? submission,
    bool isHost = false,
    VoidCallback? onEdit,
    VoidCallback? onRemove,
  }) {
    return tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: PlayerRosterRow(
          player: Player(
              name: name,
              joinedAt: DateTime.utc(2026, 5, 30),
              submission: submission),
          config: const RoomConfig(
              startingAmount: 1000,
              chipsPerUnit: 50,
              currencySymbol: CurrencySymbol.dollar),
          isHost: isHost,
          onEdit: onEdit ?? () {},
          onRemove: onRemove ?? () {},
        ),
      ),
    ));
  }

  PlayerSubmission submitted({bool absent = false}) => PlayerSubmission(
      buyInCount: 3,
      remainingChips: 2500,
      markedAbsent: absent,
      submittedAt: DateTime.utc(2026, 5, 30));

  testWidgets('submitted row shows the buy-in pill and chip count',
      (tester) async {
    await pumpRow(tester, submission: submitted());
    expect(tester.widget<BuyInPill>(find.byType(BuyInPill)).count, 3);
    expect(find.text('2500 chips'), findsOneWidget);
  });

  testWidgets('waiting and absent rows have no pill', (tester) async {
    await pumpRow(tester);
    expect(find.byType(BuyInPill), findsNothing);
    await pumpRow(tester, submission: submitted(absent: true));
    expect(find.byType(BuyInPill), findsNothing);
  });

  Future<void> swipe(WidgetTester tester, double dx) async {
    await tester.drag(find.text('Jake'), Offset(dx, 0));
    await tester.pumpAndSettle();
  }

  testWidgets('tapping the row edits; there is no row menu', (tester) async {
    var edits = 0;
    await pumpRow(tester, submission: submitted(), onEdit: () => edits++);
    expect(find.byIcon(Icons.more_horiz), findsNothing);
    await tester.tap(find.text('Jake'));
    await tester.tap(find.text('2500 chips'));
    expect(edits, 2);
  });

  testWidgets('swiping left removes a waiting player at once', (tester) async {
    var removes = 0;
    await pumpRow(tester, onRemove: () => removes++);
    await swipe(tester, -700);
    expect(find.byType(AlertDialog), findsNothing);
    expect(removes, 1);
  });

  testWidgets('swiping right or barely left removes nothing', (tester) async {
    var removes = 0;
    await pumpRow(tester, onRemove: () => removes++);
    await swipe(tester, 700);
    await swipe(tester, -100);
    expect(removes, 0);
  });

  testWidgets('a player with numbers is removed only after confirming',
      (tester) async {
    var removes = 0;
    await pumpRow(tester,
        submission: submitted(), onRemove: () => removes++);

    await swipe(tester, -700);
    expect(find.text('Remove Jake?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(removes, 0);
    expect(find.text('Jake'), findsOneWidget);

    await swipe(tester, -700);
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();
    expect(removes, 1);
  });

  testWidgets('long name ellipsizes beside pill and badge at 320 wide',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const name = 'Maximiliano Bartholomew Featherstonehaugh';
    await pumpRow(tester,
        name: name, submission: submitted(), isHost: true);
    expect(tester.takeException(), isNull);
    expect(find.byType(BuyInPill), findsOneWidget);
    expect(find.text('Host'), findsOneWidget);
    expect(tester.widget<Text>(find.text(name)).overflow,
        TextOverflow.ellipsis);
  });
}
