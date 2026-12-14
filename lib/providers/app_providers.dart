import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/group_settings.dart';
import '../services/group_sync.dart';
import '../services/embedded_server.dart';
import '../services/native_http.dart';
import '../services/network_info.dart';
import '../services/room_defaults.dart';
import '../services/room_repository.dart';
import '../services/room_store.dart';
import '../widgets/scoreboard_web_view.dart';

final roomStoreProvider = Provider<RoomStore>((ref) => RoomStore.create());

final roomRepositoryProvider = Provider<RoomRepository>((ref) {
  return RoomRepository(
    store: ref.read(roomStoreProvider),
    onSettledChanged: () {
      // Fire-and-forget; GroupSync.run never throws.
      try {
        ref.read(groupSyncProvider).run();
      } catch (_) {}
    },
  );
});

/// Overridden in main() with the real instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
      'sharedPreferencesProvider must be overridden in main()');
});

final groupSettingsProvider = Provider<GroupSettings>(
    (ref) => GroupSettings(ref.watch(sharedPreferencesProvider)));

final httpClientProvider = Provider<http.Client>((ref) {
  final c = nativeHttpClient();
  ref.onDispose(c.close);
  return c;
});

/// Opens a URL in the external browser. Overridden in tests.
typedef UrlLauncher = Future<bool> Function(Uri uri);

final urlLauncherProvider = Provider<UrlLauncher>(
    (ref) => (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication));

/// Shares text through the system share sheet. Overridden in tests.
typedef TextSharer = Future<void> Function(String text, Rect? origin);

final textSharerProvider = Provider<TextSharer>((ref) =>
    (String text, Rect? origin) =>
        Share.share(text, sharePositionOrigin: origin));

/// Creates the in-app scoreboard viewer's web view. Overridden in tests with
/// a fake so no platform web view is built.
final scoreboardWebViewProvider = Provider<ScoreboardWebViewFactory>(
    (ref) => PlatformScoreboardWebView.new);

final groupSyncProvider = Provider<GroupSync>((ref) {
  final sync = GroupSync(
    client: ref.watch(httpClientProvider),
    store: ref.watch(roomStoreProvider),
    settings: ref.watch(groupSettingsProvider),
  );
  ref.onDispose(sync.dispose);
  return sync;
});

final embeddedServerProvider = Provider<ColorUpServer>((ref) {
  final repo = ref.watch(roomRepositoryProvider);
  return ColorUpServer(repo);
});

final networkInfoProvider = Provider<NetworkInfoService>((ref) => NetworkInfoService());

/// Holds the currently-active room code that the host is viewing, plus a
/// `tick` counter that UI widgets watch to know when to re-read the room
/// snapshot. Bumped after every mutation routed through the host UI.
class HostSession {
  final String? code;
  final int tick;
  const HostSession({this.code, this.tick = 0});
  HostSession copyWith({String? code, int? tick}) =>
      HostSession(code: code ?? this.code, tick: tick ?? this.tick);
}

class HostSessionNotifier extends StateNotifier<HostSession> {
  HostSessionNotifier() : super(const HostSession());
  void setCode(String code) => state = HostSession(code: code, tick: 0);
  void bump() => state = state.copyWith(tick: state.tick + 1);
  void clear() => state = const HostSession();
}

final hostSessionProvider =
    StateNotifierProvider<HostSessionNotifier, HostSession>((ref) => HostSessionNotifier());

/// Overridden in main() with the real SharedPreferences-backed instance.
final roomDefaultsProvider = Provider<RoomDefaults>((ref) {
  throw UnimplementedError('roomDefaultsProvider must be overridden in main()');
});
