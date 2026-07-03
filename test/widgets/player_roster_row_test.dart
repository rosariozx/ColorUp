import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/theme/app_theme.dart';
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
}
