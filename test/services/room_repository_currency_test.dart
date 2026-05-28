import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/room_repository.dart';

void main() {
  test('updateRoomCurrency swaps the symbol on the active room', () async {
    final repo = RoomRepository();
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    expect(repo.snapshot(code)!.config.currencySymbol, CurrencySymbol.dollar);

    await repo.updateRoomCurrency(code: code, symbol: CurrencySymbol.yuan);
    expect(repo.snapshot(code)!.config.currencySymbol, CurrencySymbol.yuan);
    expect(repo.snapshot(code)!.config.chipsPerUnit, 50);
    expect(repo.snapshot(code)!.config.startingAmount, 1000);
  });

  test('updateRoomCurrency throws roomNotFound for unknown code', () async {
    final repo = RoomRepository();
    expect(
      () => repo.updateRoomCurrency(
          code: 'XXXX', symbol: CurrencySymbol.yuan),
      throwsA(isA<RoomError>().having(
          (e) => e.code, 'code', RoomErrorCode.roomNotFound)),
    );
  });
}
