import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/history_row.dart';

void main() {
  Room makeRoom({
    required String code,
    required CurrencySymbol currency,
    bool allSquare = false,
  }) {
    final t = DateTime.utc(2026, 5, 30);
    final r = Room(
      code: code,
      createdAt: t,
      status: RoomStatus.settled,
      settledAt: t,
      config: RoomConfig(
        startingAmount: 1000,
        chipsPerUnit: 50,
        currencySymbol: currency,
      ),
      players: <Player>[
        Player(
          name: 'Alice',
          joinedAt: t,
          submission: PlayerSubmission(
            buyInCount: 1,
            remainingChips: allSquare ? 1000 : 1500,
            submittedAt: t,
          ),
        ),
        Player(
          name: 'Bob',
          joinedAt: t,
          submission: PlayerSubmission(
            buyInCount: 1,
            remainingChips: allSquare ? 1000 : 500,
            submittedAt: t,
          ),
        ),
      ],
    );
    if (allSquare) {
      r.settlement = const Settlement(transfers: <Transfer>[]);
    } else {
      r.settlement = const Settlement(
          transfers: <Transfer>[Transfer(from: 'Bob', to: 'Alice', amount: 10.0)]);
    }
    return r;
  }

  Future<void> pump(WidgetTester tester, Room room) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: HistoryRow(room: room, onTap: () {})),
    ));
  }

  testWidgets('winner row: name + green amount + room code', (tester) async {
    await pump(tester, makeRoom(code: '1234', currency: CurrencySymbol.dollar));
    expect(find.text('Alice'), findsOneWidget);
    expect(find.textContaining('+\$10'), findsOneWidget);
    expect(find.textContaining('2 players'), findsOneWidget);
    expect(find.textContaining('#1234'), findsOneWidget);
  });

  testWidgets('all-square shows neutral copy', (tester) async {
    await pump(tester,
        makeRoom(code: '0192', currency: CurrencySymbol.dollar, allSquare: true));
    expect(find.text('All square'), findsOneWidget);
  });

  testWidgets('pot pill follows the rooms own currency', (tester) async {
    await pump(tester, makeRoom(code: '6603', currency: CurrencySymbol.yuan));
    expect(find.textContaining('¥'), findsWidgets);
  });

  testWidgets('tap fires onTap callback', (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: HistoryRow(
          room: makeRoom(code: '1234', currency: CurrencySymbol.dollar),
          onTap: () => taps++,
        ),
      ),
    ));
    await tester.tap(find.byType(HistoryRow));
    expect(taps, 1);
  });
}
