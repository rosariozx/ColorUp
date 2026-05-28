import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/player_roster_row.dart';

const _config = RoomConfig(
  startingAmount: 1000,
  chipsPerUnit: 50,
  currencySymbol: CurrencySymbol.dollar,
);

Player _submitted() => Player(name: 'Jake', joinedAt: DateTime(2026))
  ..submission = PlayerSubmission(
    buyInCount: 1,
    remainingChips: 0,
    submittedAt: DateTime(2026),
  );

void main() {
  testWidgets('submitted row shows signed net and a working ⋯ menu',
      (tester) async {
    var edited = 0;
    var absented = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: PlayerRosterRow(
          player: _submitted(),
          config: _config,
          onEdit: () => edited++,
          onAbsent: () => absented++,
        ),
      ),
    ));
    expect(find.text('Jake'), findsOneWidget);
    expect(find.text(r'-$20.00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rowMenu')));
    await tester.pumpAndSettle();
    expect(find.text('Edit numbers'), findsOneWidget);
    expect(find.text('Mark absent'), findsOneWidget);
    await tester.tap(find.text('Edit numbers'));
    await tester.pumpAndSettle();
    expect(edited, 1);
  });
}
