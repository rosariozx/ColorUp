import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import '../models/player.dart';
import '../models/room.dart';
import 'room_repository.dart';
import 'web_i18n.dart';

class ColorUpServer {
  final RoomRepository repo;
  final Future<String> Function(String assetPath) _loadAsset;
  HttpServer? _httpServer;

  ColorUpServer(this.repo, {Future<String> Function(String)? loadAsset})
      : _loadAsset = loadAsset ?? rootBundle.loadString;

  int? get port => _httpServer?.port;

  Future<void> start({InternetAddress? address, int port = 0}) async {
    _httpServer = await io.serve(
      handler,
      address ?? InternetAddress.anyIPv4,
      port,
    );
  }

  Future<void> stop() async {
    await _httpServer?.close(force: true);
    _httpServer = null;
  }

  Handler get handler {
    final router = Router();

    router.get('/r/<code>', (Request req, String code) async {
      final html = await _loadAsset('assets/web/player.html');
      final locale = _pickLocaleForRoom(repo.snapshot(code), req);
      return Response.ok(
        _inject(html, {
          'code': code,
          'translations': jsonEncode(webStrings[locale]).replaceAll('</', r'<\/'),
        }),
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    router.get('/r/<code>/result', (Request req, String code) async {
      final html = await _loadAsset('assets/web/result.html');
      final room = repo.snapshot(code);
      if (room == null) return Response.notFound('room not found');
      final locale = _pickLocaleForRoom(room, req);
      return Response.ok(
        _inject(html, {
          'code': code,
          'data': jsonEncode(_resultViewModel(room)).replaceAll('</', r'<\/'),
          'translations': jsonEncode(webStrings[locale]).replaceAll('</', r'<\/'),
        }),
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    router.get('/static/player.js', (Request _) async {
      return Response.ok(
        await _loadAsset('assets/web/player.js'),
        headers: {'content-type': 'application/javascript; charset=utf-8'},
      );
    });

    router.get('/static/player.css', (Request _) async {
      return Response.ok(
        await _loadAsset('assets/web/player.css'),
        headers: {'content-type': 'text/css; charset=utf-8'},
      );
    });

    router.get('/r/<code>/status', (Request _, String code) async {
      final Room? room = repo.snapshot(code);
      if (room == null) return _json({'ok': false, 'error': 'room not found'}, 404);
      final List<Map<String, dynamic>> players =
          room.players.map<Map<String, dynamic>>((p) {
        final PlayerSubmission? s = p.submission;
        return <String, dynamic>{
          'name': p.name,
          'submitted': s != null,
          'absent': s?.markedAbsent ?? false,
          if (s != null) 'buyInCount': s.buyInCount,
          if (s != null) 'remainingChips': s.remainingChips,
        };
      }).toList();
      return _json({
        'ok': true,
        'status': room.status.name,
        'config': <String, dynamic>{
          'startingAmount': room.config.startingAmount,
          'chipsPerUnit': room.config.chipsPerUnit,
          'currencySymbol': room.config.currencySymbol.glyph,
        },
        'players': players,
      });
    });

    router.post('/api/join', (Request req) => _handleJson(req, (body) async {
          await repo.joinRoom(code: body['code'] as String, name: body['name'] as String);
          return {'ok': true};
        }));

    router.post('/api/submit', (Request req) => _handleJson(req, (body) async {
          await repo.submitPlayer(
            code: body['code'] as String,
            name: body['name'] as String,
            buyInCount: body['buyInCount'] as int,
            remainingChips: body['remainingChips'] as int,
          );
          return {'ok': true};
        }));

    router.post('/api/mark-absent', (Request req) => _handleJson(req, (body) async {
          await repo.markAbsent(
            code: body['code'] as String,
            name: body['name'] as String,
          );
          return {'ok': true};
        }));

    router.post('/api/settle', (Request req) => _handleJson(req, (body) async {
          await repo.settleRoom(
            code: body['code'] as String,
            override: body['override'] == true,
          );
          return {'ok': true};
        }));

    return Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(_corsMiddleware)
        .addHandler(router.call);
  }

  String _pickLocale(Request req) {
    final header = req.headers['accept-language'] ?? '';
    final first = header.split(',').first.trim().toLowerCase();
    if (first.startsWith('zh')) return 'zh';
    return 'en';
  }

  /// Players see the room's host locale. Falls back to the request's
  /// Accept-Language only when no room is available (e.g. join with a stale
  /// code) or when the room was created without a captured locale.
  String _pickLocaleForRoom(Room? room, Request req) {
    final hostLocale = room?.config.hostLocale?.toLowerCase();
    if (hostLocale != null) {
      return hostLocale.startsWith('zh') ? 'zh' : 'en';
    }
    return _pickLocale(req);
  }

  String _localizeRoomError(String locale, RoomError e) {
    final key = roomErrorWebKey[e.code.name];
    if (key == null) return e.message;
    var template = webStrings[locale]?[key] ?? webStrings['en']![key] ?? e.message;
    if (e.extras != null) {
      e.extras!.forEach((k, v) {
        template = template.replaceAll('{$k}', '$v');
      });
    }
    return template;
  }

  Future<Response> _handleJson(
    Request req,
    Future<Map<String, dynamic>> Function(Map<String, dynamic>) fn,
  ) async {
    Map<String, dynamic>? body;
    try {
      body = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
      return _json(await fn(body));
    } on RoomError catch (e) {
      final code = body?['code'] as String?;
      final room = code == null ? null : repo.snapshot(code);
      final locale = _pickLocaleForRoom(room, req);
      return _json({
        'ok': false,
        'code': e.code.name,
        'error': _localizeRoomError(locale, e),
      }, 400);
    } catch (e) {
      return _json({'ok': false, 'code': 'badRequest', 'error': 'bad request'}, 400);
    }
  }

  Response _json(Map<String, dynamic> body, [int status = 200]) {
    return Response(
      status,
      body: jsonEncode(body),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Middleware get _corsMiddleware => (handler) {
        return (req) async {
          if (req.method == 'OPTIONS') {
            return Response.ok('', headers: _corsHeaders);
          }
          final res = await handler(req);
          return res.change(headers: {...res.headers, ..._corsHeaders});
        };
      };

  static const _corsHeaders = {
    'access-control-allow-origin': '*',
    'access-control-allow-methods': 'GET, POST, OPTIONS',
    'access-control-allow-headers': 'content-type',
  };

  String _inject(String template, Map<String, String> vars) {
    var out = template;
    vars.forEach((k, v) => out = out.replaceAll('{{$k}}', v));
    return out;
  }

  Map<String, dynamic> _resultViewModel(Room room) {
    final transfers = room.settlement?.transfers ?? [];
    final active = room.players
        .where((p) => p.submission != null && !p.submission!.markedAbsent)
        .toList();
    final cards = active.map((p) {
      final chipsIn = p.submission!.buyInCount * room.config.startingAmount;
      final netMoney =
          ((p.submission!.remainingChips - chipsIn) / room.config.chipsPerUnit * 100).round() / 100;
      return {
        'name': p.name,
        'netMoney': netMoney,
        'paying': transfers
            .where((t) => t.from == p.name)
            .map((t) => {'to': t.to, 'amount': t.amount})
            .toList(),
        'receiving': transfers
            .where((t) => t.to == p.name)
            .map((t) => {'from': t.from, 'amount': t.amount})
            .toList(),
      };
    }).toList()
      ..sort((a, b) => (b['netMoney'] as num).compareTo(a['netMoney'] as num));

    return {
      'code': room.code,
      'symbol': room.config.currencySymbol.glyph,
      'startingAmount': room.config.startingAmount,
      'chipsPerUnit': room.config.chipsPerUnit.round(),
      'adjustmentChips': room.settlement?.adjustmentChips,
      'cards': cards,
    };
  }
}
