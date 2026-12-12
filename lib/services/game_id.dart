import 'package:crypto/crypto.dart';

/// Deterministic UUID-formatted id (version 5 nibble) for a stored room that
/// has no `id`: SHA-1 of `"$code|<createdAt UTC ISO-8601>"`.
String legacyGameId(String code, DateTime createdAt) {
  final digest =
      sha1.convert('$code|${createdAt.toUtc().toIso8601String()}'.codeUnits);
  final b = List<int>.from(digest.bytes.sublist(0, 16));
  b[6] = (b[6] & 0x0f) | 0x50;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
