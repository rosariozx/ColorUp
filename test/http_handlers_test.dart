import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/shelf.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/embedded_server.dart';
import 'package:colorup/services/room_repository.dart';

Future<String> fakeAsset(String path) async {
  // Minimal stubs that satisfy the server without bundling real Flutter assets in tests
  if (path.endsWith('.html')) return '<html>{{code}}</html>';
  return '';
}

void main() {
  late RoomRepository repo;
  late ColorUpServer server;

  setUp(() {
    repo = RoomRepository();
    server = ColorUpServer(repo, loadAsset: fakeAsset);
  });

  Future<Response> hit(String method, String path, {Object? body}) async {
    final req = Request(
      method,
      Uri.parse('http://localhost$path'),
      body: body == null ? null : jsonEncode(body),
      headers: body == null ? null : {'content-type': 'application/json'},
    );
    return server.handler(req);
  }

  test('join → submit → settle happy path via HTTP', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );

    var res = await hit('POST', '/api/join', body: {'code': code, 'name': 'Alice'});
    expect(res.statusCode, 200);
    res = await hit('POST', '/api/join', body: {'code': code, 'name': 'Bob'});
    expect(res.statusCode, 200);
    res = await hit('POST', '/api/submit',
        body: {'code': code, 'name': 'Alice', 'buyInCount': 1, 'remainingChips': 1500});
    expect(res.statusCode, 200);
    res = await hit('POST', '/api/submit',
        body: {'code': code, 'name': 'Bob', 'buyInCount': 1, 'remainingChips': 500});
    expect(res.statusCode, 200);
    res = await hit('POST', '/api/settle', body: {'code': code});
    expect(res.statusCode, 200);

    final room = repo.snapshot(code)!;
    expect(room.status, RoomStatus.settled);
  });

  test('rejects join on missing room with 400', () async {
    final res = await hit('POST', '/api/join', body: {'code': '9999', 'name': 'X'});
    expect(res.statusCode, 400);
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['error'], contains('room not found'));
    expect(body['code'], 'roomNotFound');
  });

  test('status endpoint returns roster', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'Alice');
    final res = await hit('GET', '/r/$code/status');
    expect(res.statusCode, 200);
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['status'], 'open');
    expect(body['players'], hasLength(1));
  });
}
