import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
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
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ResultShareCard(room: makeSettledRoom())),
    ));
    await tester.pumpAndSettle();

    // Each name appears as a card header and again in a counterparty's
    // transfer line (Bob pays Alice; Alice receives from Bob), so >= 1.
    expect(find.text('Alice'), findsWidgets);
    expect(find.text('Bob'), findsWidgets);
    expect(find.text('+\$10.00'), findsOneWidget); // Alice net
    expect(find.text('-\$10.00'), findsOneWidget); // Bob net
    expect(find.text('Settled with ColorUp'), findsOneWidget); // footer
  });
}
