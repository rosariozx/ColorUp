import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'screens/landing_screen.dart';
import 'screens/host_screen.dart';
import 'screens/host_result_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, __) => const LandingScreen()),
      GoRoute(path: '/room', builder: (_, __) => const HostScreen()),
      GoRoute(path: '/result', builder: (_, __) => const HostResultScreen()),
    ],
  );
});
