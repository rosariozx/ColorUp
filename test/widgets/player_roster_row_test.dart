import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/buy_in_pill.dart';
import 'package:colorup/widgets/player_roster_row.dart';

void main() {
  testWidgets('submitted row shows signed net and Edit/Remove menu',
      (tester) async {
    String? action;
    final player = Player(
      name: 'Jake',
      joinedAt: DateTime.utc(2026, 5, 30),
      submission: PlayerSubmission(
          buyInCount: 1,
          remainingChips: 500,
          submittedAt: DateTime.utc(2026, 5, 30)),
    );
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
          isHost: false,
          onEdit: () => action = 'edit',
          onRemove: () => action = 'remove',
        ),
      ),
    ));
    expect(find.text('Jake'), findsOneWidget);
    expect(find.text(r'-$10.00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('rowMenu')));
    await tester.pumpAndSettle();
    expect(find.text('Edit numbers'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
    expect(find.text('Mark absent'), findsNothing);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(action, 'remove');
  });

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
          onRemove: () {},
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

  testWidgets('tapping the row edits; opening the menu does not',
      (tester) async {
    var edits = 0;
    await pumpRow(tester, submission: submitted(), onEdit: () => edits++);
    await tester.tap(find.byKey(const Key('rowMenu')));
    await tester.pumpAndSettle();
    expect(edits, 0);
    await tester.tapAt(const Offset(2, 2)); // dismiss the menu
    await tester.pumpAndSettle();
    expect(edits, 0);
    await tester.tap(find.text('Jake'));
    expect(edits, 1);
    await tester.tap(find.text('2500 chips'));
    expect(edits, 2);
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
