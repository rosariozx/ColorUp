import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/room.dart';
import '../services/embedded_server.dart';
import '../services/network_info.dart';
import '../services/room_repository.dart';

final roomRepositoryProvider = Provider<RoomRepository>((ref) => RoomRepository());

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

/// Convenience: the currently-active room (or null).
final currentRoomProvider = Provider<Room?>((ref) {
  final session = ref.watch(hostSessionProvider);
  if (session.code == null) return null;
  return ref.watch(roomRepositoryProvider).snapshot(session.code!);
});
