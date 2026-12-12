import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/edit_draft.dart';
import 'package:colorup/services/room_repository.dart';

Future<(RoomRepository, Room)> settledRoom() async {
  final repo = RoomRepository();
  final code = await repo.createRoom(
    startingAmount: 1000,
    chipsPerUnit: 50,
    currencySymbol: CurrencySymbol.dollar,
    hostLocale: 'zh',
  );
  for (final n in <String>['Alice', 'Bob', 'Cara']) {
    await repo.joinRoom(code: code, name: n);
  }
  await repo.submitPlayer(
      code: code, name: 'Alice', buyInCount: 1, remainingChips: 1500);
  await repo.submitPlayer(
      code: code, name: 'Bob', buyInCount: 1, remainingChips: 500);
  final room = repo.snapshot(code)!;
  // Cara sat out: an absent submission must survive the copy.
  room.players[2].submission = PlayerSubmission(
    buyInCount: 0,
    remainingChips: 0,
    submittedAt: DateTime.now(),
    markedAbsent: true,
  );
  await repo.settleRoom(code: code);
  return (repo, repo.snapshot(code)!);
}

void main() {
  test('draft is an open, unsettled deep copy in its own repository',
      () async {
    final (_, room) = await settledRoom();
    final draft = EditDraft.from(room);

    expect(draft.code, room.code);
    final copy = draft.repo.snapshot(draft.code)!;
    expect(identical(copy, room), isFalse);
    expect(copy.status, RoomStatus.open);
    expect(copy.settlement, isNull);
    expect(copy.settledAt, isNull);
    expect(copy.createdAt.isAtSameMomentAs(room.createdAt), isTrue);
    expect(copy.config.hostLocale, 'zh');
    expect(copy.config.startingAmount, 1000);
    expect(copy.players.map((p) => p.name), <String>['Alice', 'Bob', 'Cara']);
    expect(copy.players[0].submission!.remainingChips, 1500);
    expect(copy.players[2].submission!.markedAbsent, isTrue);
    expect(draft.hasChanges, isFalse);
  });

  test('mutating the draft leaves the original and real repo untouched',
      () async {
    final (repo, room) = await settledRoom();
    final draft = EditDraft.from(room);

    await draft.repo.submitPlayer(
        code: draft.code, name: 'Alice', buyInCount: 2, remainingChips: 2500);
    await draft.repo.removePlayer(code: draft.code, name: 'Bob');
    await draft.repo.joinRoom(code: draft.code, name: 'Dan');

    expect(draft.hasChanges, isTrue);
    final real = repo.snapshot(room.code)!;
    expect(real.status, RoomStatus.settled);
    expect(real.settlement, isNotNull);
    expect(real.players.map((p) => p.name), <String>['Alice', 'Bob', 'Cara']);
    expect(real.players[0].submission!.remainingChips, 1500);
    expect(draft.original.players.map((p) => p.name),
        <String>['Alice', 'Bob', 'Cara']);
  });

  test('re-submitting the same numbers is not a change', () async {
    final (_, room) = await settledRoom();
    final draft = EditDraft.from(room);
    await draft.repo.submitPlayer(
        code: draft.code, name: 'Alice', buyInCount: 1, remainingChips: 1500);
    expect(draft.hasChanges, isFalse);
  });

  test('reopen makes a settled draft editable again', () async {
    final (_, room) = await settledRoom();
    final draft = EditDraft.from(room);
    await draft.repo.settleRoom(code: draft.code);
    draft.reopen();
    final copy = draft.repo.snapshot(draft.code)!;
    expect(copy.status, RoomStatus.open);
    expect(copy.settlement, isNull);
    expect(copy.settledAt, isNull);
  });
}
