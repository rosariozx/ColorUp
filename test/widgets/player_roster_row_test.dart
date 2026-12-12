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

  final Finder remove = find.byKey(const Key('rowRemove'));

  testWidgets('swiping left only reveals Remove; tapping it removes',
      (tester) async {
    var removes = 0;
    var edits = 0;
    await pumpRow(tester,
        submission: submitted(),
        onEdit: () => edits++,
        onRemove: () => removes++);
    expect(remove, findsNothing);

    await swipe(tester, -700);
    expect(remove, findsOneWidget);
    expect(removes, 0);

    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(removes, 1);
    expect(edits, 0);
    expect(remove, findsNothing);
  });

  testWidgets('a right swipe or a small left swipe reveals nothing',
      (tester) async {
    await pumpRow(tester);
    await swipe(tester, 700);
    expect(remove, findsNothing);
    await tester.timedDrag(find.text('Jake'), const Offset(-50, 0),
        const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(remove, findsNothing);
  });

  testWidgets('an open row shuts on tap or swipe back, without editing',
      (tester) async {
    var edits = 0;
    var removes = 0;
    await pumpRow(tester,
        onEdit: () => edits++, onRemove: () => removes++);

    await swipe(tester, -700);
    // The name stays on screen beside the button.
    expect(tester.getTopLeft(find.text('Jake')).dx, greaterThanOrEqualTo(0));
    await tester.tap(find.text('Jake'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(remove, findsNothing);
    expect(edits, 0);

    await swipe(tester, -700);
    await swipe(tester, 700);
    expect(remove, findsNothing);

    await swipe(tester, -700);
    await tester.tapAt(const Offset(400, 500)); // outside the row
    await tester.pumpAndSettle();
    expect(remove, findsNothing);
    expect(removes, 0);

    await tester.tap(find.text('Jake'));
    expect(edits, 1);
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

    // Still fits with the Remove button taking its share of the width.
    await tester.drag(find.text(name), const Offset(-250, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rowRemove')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
