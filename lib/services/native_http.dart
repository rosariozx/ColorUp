import 'dart:io' show Platform;

import 'package:cronet_http/cronet_http.dart';
import 'package:cupertino_http/cupertino_http.dart';
import 'package:http/http.dart' as http;

/// An HTTP client on the platform's own networking, so requests follow the
/// phone's proxy and VPN settings. Dart's built-in client ignores the system
/// proxy, which leaves the group server unreachable from networks that block
/// it. On Android without Google Play services (common in mainland China)
/// Cronet is unavailable and this falls back to the Dart client.
http.Client nativeHttpClient() {
  if (Platform.isIOS || Platform.isMacOS) {
    return CupertinoClient.defaultSessionConfiguration();
  }
  if (Platform.isAndroid) {
    try {
      final CronetEngine engine = CronetEngine.build(
          cacheMode: CacheMode.disabled, userAgent: 'ColorUp');
      return CronetClient.fromCronetEngine(engine, closeEngine: true);
    } catch (_) {}
  }
  return http.Client();
}
