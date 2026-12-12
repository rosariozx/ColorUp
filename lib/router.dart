import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'screens/create_room_screen.dart';
import 'screens/group_join_screen.dart';
import 'screens/history_result_screen.dart';
import 'screens/history_screen.dart';
import 'screens/host_result_screen.dart';
import 'screens/host_screen.dart';
import 'screens/hub_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    routes: <RouteBase>[
      GoRoute(path: '/', builder: (_, __) => const HubScreen()),
      GoRoute(path: '/create', builder: (_, __) => const CreateRoomScreen()),
      GoRoute(path: '/room', builder: (_, __) => const HostScreen()),
      GoRoute(path: '/result', builder: (_, __) => const HostResultScreen()),
      GoRoute(
        path: '/result/:id',
        builder: (_, state) => HistoryResultScreen(
          id: state.pathParameters['id']!,
        ),
      ),
      GoRoute(path: '/group', builder: (_, __) => const GroupJoinScreen()),
      GoRoute(path: '/history', builder: (_, __) => const HistoryScreen()),
    ],
  );
});
