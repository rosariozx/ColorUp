import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/services/result_share.dart';

Room room() {
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  final r = Room(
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
        name: 'Jake',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 2, remainingChips: 1000, submittedAt: epoch),
      ),
      Player(
        name: 'William',
        joinedAt: epoch,
        submission: PlayerSubmission(
            buyInCount: 1, remainingChips: 1000 + 1000, submittedAt: epoch),
      ),
    ],
  );
  r.settlement = const Settlement(
    transfers: [Transfer(from: 'Jake', to: 'William', amount: 20.0)],
  );
  return r;
}

void main() {
  test('en copy-as-text includes buy-in counts', () {
    final text = resultText(lookupAppLocalizations(const Locale('en')), room());
    expect(text, contains('Jake: -\$20.00 (2 buy-ins)'));
    expect(text, contains('(1 buy-in)'));
    expect(text.split('\n').firstWhere((l) => l.startsWith('William:')),
        endsWith('(1 buy-in)'));
  });

  test('zh copy-as-text includes buy-in counts', () {
    final text = resultText(lookupAppLocalizations(const Locale('zh')), room());
    expect(text, contains('(买入2次)'));
  });
}
