import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'router.dart';

class ColorUpApp extends ConsumerWidget {
  const ColorUpApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'ColorUp',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0B0D10),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF59E0B),
          onPrimary: Colors.black,
          surface: Color(0xFF161A1F),
        ),
        textTheme: const TextTheme().apply(
          bodyColor: const Color(0xFFE7EAEE),
          displayColor: const Color(0xFFE7EAEE),
        ),
      ),
      routerConfig: router,
    );
  }
}
