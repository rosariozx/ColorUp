import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/embedded_server.dart';
import '../services/network_info.dart';
import '../services/room_defaults.dart';
import '../services/room_repository.dart';
import '../services/room_store.dart';

final roomStoreProvider = Provider<RoomStore>((ref) => RoomStore.create());

final roomRepositoryProvider = Provider<RoomRepository>((ref) {
  return RoomRepository(store: ref.read(roomStoreProvider));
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
