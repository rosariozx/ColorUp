import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/locale_provider.dart';
import 'router.dart';

class ColorUpApp extends ConsumerWidget {
  const ColorUpApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeProvider);
    return MaterialApp.router(
      title: 'ColorUp',
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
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
      // Tap any empty area to dismiss the keyboard. Translucent hit testing
      // lets buttons, fields, and list scrolling keep working — only taps no
      // interactive child claims fall through to unfocus.
      builder: (context, child) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: child,
        );
      },
    );
  }
}
