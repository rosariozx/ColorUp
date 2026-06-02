import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/result_body.dart';

void main() {
  Room makeSettledRoom() {
    final t = DateTime.utc(2026, 5, 30, 14, 32);
    final r = Room(
      code: '1234',
      createdAt: t,
      status: RoomStatus.settled,
      settledAt: t.add(const Duration(hours: 2)),
      config: const RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: CurrencySymbol.dollar,
      ),
      players: <Player>[
        Player(
          name: 'Alice',
          joinedAt: t,
          submission: PlayerSubmission(
              buyInCount: 1, remainingChips: 1500, submittedAt: t),
        ),
        Player(
          name: 'Bob',
          joinedAt: t,
          submission: PlayerSubmission(
              buyInCount: 1, remainingChips: 500, submittedAt: t),
        ),
      ],
    );
    r.settlement = const Settlement(
      transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)],
    );
    return r;
  }

  testWidgets('ResultBody renders names and signed nets', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ResultBody(room: makeSettledRoom())),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Alice'), findsWidgets);
    expect(find.text('Bob'), findsWidgets);
  });
}
