import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/shelf.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/services/embedded_server.dart';
import 'package:colorup/services/room_repository.dart';
import 'package:colorup/services/web_i18n.dart';

Future<String> fakeAsset(String path) async {
  if (path.endsWith('player.html')) {
    return '<html data-code="{{code}}"><script>window.T={{translations}};</script></html>';
  }
  if (path.endsWith('result.html')) {
    return '<html data-payload=\'{{data}}\'><script>window.T={{translations}};</script></html>';
  }
  return '';
}

void main() {
  late RoomRepository repo;
  late ColorUpServer server;

  setUp(() {
    repo = RoomRepository();
    server = ColorUpServer(repo, loadAsset: fakeAsset);
  });

  Future<Response> hit(String method, String path,
      {Object? body, Map<String, String>? headers}) async {
    final req = Request(
      method,
      Uri.parse('http://localhost$path'),
      body: body == null ? null : jsonEncode(body),
      headers: {
        if (body != null) 'content-type': 'application/json',
        ...?headers,
      },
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

  test('rejects join on missing room with 400 and includes code', () async {
    final res = await hit('POST', '/api/join', body: {'code': '9999', 'name': 'X'});
    expect(res.statusCode, 400);
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['code'], 'roomNotFound');
    expect(body['error'], 'Room not found'); // default English
  });

  test('localizes RoomError per Accept-Language', () async {
    final res = await hit('POST', '/api/join',
        body: {'code': '9999', 'name': 'X'},
        headers: {'accept-language': 'zh-CN,zh;q=0.9,en;q=0.8'});
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['code'], 'roomNotFound');
    expect(body['error'], '找不到房间');
  });

  test('conservationFailed error substitutes delta in localized template', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'A');
    await repo.joinRoom(code: code, name: 'B');
    await repo.submitPlayer(code: code, name: 'A', buyInCount: 1, remainingChips: 1500);
    await repo.submitPlayer(code: code, name: 'B', buyInCount: 1, remainingChips: 400);

    final res = await hit('POST', '/api/settle',
        body: {'code': code}, headers: {'accept-language': 'zh'});
    expect(res.statusCode, 400);
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['code'], 'conservationFailed');
    expect(body['error'], '相差 100 筹码');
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
    expect(body['config'], isA<Map>());
    expect(body['config']['startingAmount'], isA<int>());
    expect(body['config']['chipsPerUnit'], anyOf(isA<int>(), isA<double>()));
    expect(body['config']['currencySymbol'], isA<String>());
  });

  test('status endpoint includes submission details for submitted players', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'Alice');
    await repo.joinRoom(code: code, name: 'Bob');
    await repo.submitPlayer(
        code: code, name: 'Alice', buyInCount: 2, remainingChips: 1800);
    final res = await hit('GET', '/r/$code/status');
    expect(res.statusCode, 200);
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    final players = body['players'] as List;
    final submitter = players.cast<Map>().firstWhere(
          (p) => p['submitted'] == true,
          orElse: () => <String, dynamic>{},
        );
    expect(submitter, isNotEmpty);
    expect(submitter['buyInCount'], isA<int>());
    expect(submitter['remainingChips'], isA<int>());
    // Non-submitted player must NOT expose submission fields.
    final nonSubmitter = players.cast<Map>().firstWhere(
          (p) => p['submitted'] == false,
          orElse: () => <String, dynamic>{},
        );
    expect(nonSubmitter.containsKey('buyInCount'), isFalse);
    expect(nonSubmitter.containsKey('remainingChips'), isFalse);
  });

  test('status endpoint returns formerNames only for renamed players', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await hit('POST', '/api/join', body: {'code': code, 'name': 'Alice'});
    await repo.joinRoom(code: code, name: 'Bob');
    expect(repo.snapshot(code)!.players.map((p) => p.joinedFromBrowser),
        [true, false]);
    await repo.renamePlayer(code: code, name: 'Alice', newName: 'Alicia');
    final res = await hit('GET', '/r/$code/status');
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    final players = (body['players'] as List).cast<Map>();
    expect(players.first['name'], 'Alicia');
    expect(players.first['formerNames'], ['Alice']);
    expect(players.last.containsKey('formerNames'), isFalse);
  });

  test('player.html injects translations script', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    final res = await hit('GET', '/r/$code', headers: {'accept-language': 'zh'});
    final body = await res.readAsString();
    expect(body, contains('"loading":"加载中…"'));
  });

  test('host locale wins over Accept-Language for player UI', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
      hostLocale: 'zh',
    );
    final res = await hit('GET', '/r/$code', headers: {'accept-language': 'en-US'});
    final body = await res.readAsString();
    expect(body, contains('"loading":"加载中…"'));
  });

  test('host locale wins over Accept-Language for server errors', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
      hostLocale: 'zh',
    );
    await repo.joinRoom(code: code, name: 'Alice');
    // Second join with same name from an English-locale browser still gets
    // the Chinese error because the room's hostLocale is zh.
    final res = await hit('POST', '/api/join',
        body: {'code': code, 'name': 'alice'},
        headers: {'accept-language': 'en-US'});
    expect(res.statusCode, 400);
    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['code'], 'nameTaken');
    expect(body['error'], '名字已被占用');
  });

  test('player.html falls back to English when Accept-Language missing', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    final res = await hit('GET', '/r/$code');
    final body = await res.readAsString();
    expect(body, contains('"loading":"Loading…"'));
  });

  test('result.html injects translations for zh locale', () async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'A');
    await repo.joinRoom(code: code, name: 'B');
    await repo.submitPlayer(code: code, name: 'A', buyInCount: 1, remainingChips: 1500);
    await repo.submitPlayer(code: code, name: 'B', buyInCount: 1, remainingChips: 500);
    await repo.settleRoom(code: code);

    final res = await hit('GET', '/r/$code/result', headers: {'accept-language': 'zh'});
    expect(res.statusCode, 200);
    final body = await res.readAsString();
    expect(body, contains('"settlement":"结算"'));
  });

  Future<String> settledCode() async {
    final code = await repo.createRoom(
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: CurrencySymbol.dollar,
    );
    await repo.joinRoom(code: code, name: 'A');
    await repo.joinRoom(code: code, name: 'B');
    await repo.submitPlayer(code: code, name: 'A', buyInCount: 2, remainingChips: 2500);
    await repo.submitPlayer(code: code, name: 'B', buyInCount: 1, remainingChips: 500);
    await repo.settleRoom(code: code);
    return code;
  }

  test('result.html includes buy-in counts and legend (en)', () async {
    final code = await settledCode();
    final res = await hit('GET', '/r/$code/result');
    final body = await res.readAsString();
    expect(body, contains('"buyInCount":2'));
    expect(body, contains('"buyInsLegend":"buy-ins"'));
  });

  test('result.html includes buy-in legend for zh', () async {
    final code = await settledCode();
    final res = await hit('GET', '/r/$code/result', headers: {'accept-language': 'zh'});
    expect(await res.readAsString(), contains('"buyInsLegend":"买入次数"'));
  });

  test('webStrings en and zh have identical keys', () {
    expect(webStrings['en']!.keys.toSet(), webStrings['zh']!.keys.toSet());
  });
}
