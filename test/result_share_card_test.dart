import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/buy_in_pill.dart';
import 'package:colorup/widgets/result_share_card.dart';

Room makeSettledRoom() {
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  final room = Room(
    code: '1234',
    createdAt: epoch,
    status: RoomStatus.settled,
    config: const RoomConfig(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    ),
    players: [
      Player(
        name: 'Alice',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 1500, submittedAt: epoch),
      ),
      Player(
        name: 'Bob',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 500, submittedAt: epoch),
      ),
    ],
  );
  room.settlement = const Settlement(
    transfers: [Transfer(from: 'Bob', to: 'Alice', amount: 10.0)],
  );
  return room;
}

void main() {
  testWidgets('renders player names, nets, and a transfer', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ResultShareCard(room: makeSettledRoom())),
    ));
    await tester.pumpAndSettle();

    // Each name appears in the winner banner / standings / transfer rows,
    // so >= 1. Alice's +$10.00 shows in both the winner banner and the
    // standings row; Bob's -$10.00 shows in the standings row only.
    expect(find.text('Alice'), findsWidgets);
    expect(find.text('Bob'), findsWidgets);
    expect(find.text('+\$10.00'), findsWidgets); // winner banner + standings
    expect(find.text('-\$10.00'), findsOneWidget); // Bob standings net
    expect(find.text('Settled with ColorUp'), findsOneWidget); // footer
  });

  testWidgets('shows a buy-in pill per player and a legend', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ResultShareCard(room: makeSettledRoom())),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(BuyInPill), findsNWidgets(2));
    expect(find.text('🪙'), findsNothing);
    expect(find.text('buy-ins'), findsOneWidget);
    expect(find.text('💸'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
