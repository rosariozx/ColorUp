# Stage 1 — Clean Slate Design-System Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Establish the Clean Slate design-system foundation — light/dark color tokens, brand fonts, OS-following themes, reusable widgets, and motion/haptics helpers — that every later UI stage builds on.

**Architecture:** Tokens live as plain `Color` constants (`AppColors`); non-Material tokens (win/loss/muted/border/surfaceAlt) ride on a `ThemeExtension` (`AppPalette`) so screens read them via `Theme.of(context)`. `AppTheme` builds `lightTheme`/`darkTheme` `ThemeData` from those tokens + a `TextTheme` (`AppText`) backed by bundled fonts. `app.dart` wires both themes with `ThemeMode.system`. Reusable widgets (`ChipMark`, buttons, `AppCard`, `AppIconButton`, `AppField`) and helpers (`AppMotion`, `AppHaptics`) are added under `lib/theme/` and `lib/widgets/`.

**Tech Stack:** Flutter 3.44 / Dart 3.12, Material 3, Riverpod, bundled OFL fonts, `HapticFeedback` (core, no new deps).

> **Post-implementation update (font choice):** the bundled fonts below were initially Space Grotesk / Inter / Space Mono; after review the user picked **Plus Jakarta Sans (display) + Inter (body) + DM Mono (mono)** (option C). The shipped code uses those family names (`PlusJakartaSans`, `Inter`, `DMMono`); Task 1 / Task 4 code blocks below show the original names for historical accuracy.

**Conventions (enforced by `analysis_options.yaml`):** single quotes, explicit return types, no `print`. Quality gate per task: `flutter analyze` → 0 issues, `flutter test` → all green. The USER runs Xcode device builds — do NOT run `flutter run/build/install`.

**Note on interim look:** This stage wires `ThemeMode.system` and a real light theme, but the existing screens still use hardcoded dark colors (`Colors.white54`, etc.) until Stage 2. Until then **light mode will look unstyled** — that's expected; keep the test phone in dark mode for interim builds.

---

## File Structure

**Create:**
- `assets/fonts/` — bundled TTFs (4 files)
- `lib/theme/app_colors.dart` — semantic color constants (light + dark)
- `lib/theme/app_palette.dart` — `AppPalette` `ThemeExtension` (win/loss/muted/border/surfaceAlt)
- `lib/theme/app_text.dart` — text styles + `TextTheme` builder
- `lib/theme/app_theme.dart` — `AppTheme.light` / `AppTheme.dark` `ThemeData`
- `lib/theme/app_motion.dart` — durations/curves + reduce-motion helper
- `lib/theme/app_haptics.dart` — semantic haptic helpers
- `lib/widgets/chip_mark.dart` — poker-chip + open-ring "C" mark (`CustomPaint`)
- `lib/widgets/secondary_button.dart` — outline button
- `lib/widgets/app_card.dart` — Clean Slate surface card
- `lib/widgets/app_icon_button.dart` — app-bar icon/glyph button
- Tests under `test/theme/` and `test/widgets/`

**Modify:**
- `pubspec.yaml` — add `fonts:` section
- `lib/app.dart` — wire `theme`/`darkTheme`/`themeMode`
- `lib/widgets/primary_button.dart` — restyle to tokens
- `lib/widgets/labeled_field.dart` → rework into `AppField` (label + hint + error + suffix)

---

### Task 1: Bundle brand fonts

**Files:**
- Create: `assets/fonts/SpaceGrotesk-wght.ttf`, `assets/fonts/Inter-opsz-wght.ttf`, `assets/fonts/SpaceMono-Regular.ttf`, `assets/fonts/SpaceMono-Bold.ttf`
- Modify: `pubspec.yaml`

- [ ] **Step 1: Create the fonts dir and fetch the TTFs**

Run:
```bash
cd /Users/williamchen/Documents/GitHub/ColorUp
mkdir -p assets/fonts
curl -fL -o assets/fonts/SpaceGrotesk-wght.ttf "https://github.com/google/fonts/raw/main/ofl/spacegrotesk/SpaceGrotesk%5Bwght%5D.ttf"
curl -fL -o assets/fonts/Inter-opsz-wght.ttf "https://github.com/google/fonts/raw/main/ofl/inter/Inter%5Bopsz%2Cwght%5D.ttf"
curl -fL -o assets/fonts/SpaceMono-Regular.ttf "https://github.com/google/fonts/raw/main/ofl/spacemono/SpaceMono-Regular.ttf"
curl -fL -o assets/fonts/SpaceMono-Bold.ttf "https://github.com/google/fonts/raw/main/ofl/spacemono/SpaceMono-Bold.ttf"
```
Expected: four files in `assets/fonts/`, each > 50 KB.
If a URL 404s (Google reorganizes paths), download the family from https://fonts.google.com and place the static/variable TTF at the same path — this is the only non-code step; escalate to the user if network is blocked.

- [ ] **Step 2: Verify the files exist and are non-trivial**

Run: `ls -l assets/fonts/ && du -h assets/fonts/*`
Expected: 4 `.ttf` files, none 0-byte.

- [ ] **Step 3: Declare the fonts in pubspec.yaml**

In `pubspec.yaml`, under the existing `flutter:` block (which already has `uses-material-design`, `generate`, `assets`), add a `fonts:` key at the same indent level as `assets:`:

```yaml
  fonts:
    - family: SpaceGrotesk
      fonts:
        - asset: assets/fonts/SpaceGrotesk-wght.ttf
    - family: Inter
      fonts:
        - asset: assets/fonts/Inter-opsz-wght.ttf
    - family: SpaceMono
      fonts:
        - asset: assets/fonts/SpaceMono-Regular.ttf
        - asset: assets/fonts/SpaceMono-Bold.ttf
          weight: 700
```

Also add `assets/fonts/` is NOT required (fonts are referenced directly), but leave the existing `assets: - assets/web/` untouched.

- [ ] **Step 4: Resolve packages and analyze**

Run: `flutter pub get && flutter analyze`
Expected: pub get succeeds; analyze reports "No issues found!".

- [ ] **Step 5: Commit**

```bash
git add assets/fonts pubspec.yaml
git commit -m "feat(theme): bundle Space Grotesk, Inter, Space Mono fonts"
```

---

### Task 2: Color tokens (`AppColors`)

**Files:**
- Create: `lib/theme/app_colors.dart`
- Test: `test/theme/app_colors_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_colors.dart';

void main() {
  test('light tokens match the locked palette', () {
    expect(AppColors.bgLight, const Color(0xFFFAFBFD));
    expect(AppColors.surfaceLight, const Color(0xFFFFFFFF));
    expect(AppColors.accentLight, const Color(0xFF5B5BD6));
    expect(AppColors.inkLight, const Color(0xFF0F172A));
    expect(AppColors.winLight, const Color(0xFF079669));
    expect(AppColors.lossLight, const Color(0xFFE11D48));
  });

  test('dark tokens match the locked palette', () {
    expect(AppColors.bgDark, const Color(0xFF0E1117));
    expect(AppColors.surfaceDark, const Color(0xFF161B26));
    expect(AppColors.accentDark, const Color(0xFF818CF8));
    expect(AppColors.inkDark, const Color(0xFFE8ECF4));
    expect(AppColors.winDark, const Color(0xFF34D399));
    expect(AppColors.lossDark, const Color(0xFFFB7185));
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/theme/app_colors_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:colorup/theme/app_colors.dart'`.

- [ ] **Step 3: Implement `AppColors`**

```dart
import 'package:flutter/material.dart';

/// Clean Slate semantic color tokens (light / dark).
/// Locked in docs/superpowers/specs/2026-05-24-ui-polish-backlog.md.
class AppColors {
  AppColors._();

  // Light
  static const Color bgLight = Color(0xFFFAFBFD);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceAltLight = Color(0xFFF1F4F9);
  static const Color borderLight = Color(0xFFE6EAF0);
  static const Color accentLight = Color(0xFF5B5BD6);
  static const Color inkLight = Color(0xFF0F172A);
  static const Color mutedLight = Color(0xFF64748B);
  static const Color winLight = Color(0xFF079669);
  static const Color lossLight = Color(0xFFE11D48);

  // Dark
  static const Color bgDark = Color(0xFF0E1117);
  static const Color surfaceDark = Color(0xFF161B26);
  static const Color surfaceAltDark = Color(0xFF1E2533);
  static const Color borderDark = Color(0xFF2A3242);
  static const Color accentDark = Color(0xFF818CF8);
  static const Color inkDark = Color(0xFFE8ECF4);
  static const Color mutedDark = Color(0xFF94A3B8);
  static const Color winDark = Color(0xFF34D399);
  static const Color lossDark = Color(0xFFFB7185);
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/theme/app_colors_test.dart`
Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_colors.dart test/theme/app_colors_test.dart
git commit -m "feat(theme): Clean Slate color tokens"
```

---

### Task 3: `AppPalette` theme extension

**Files:**
- Create: `lib/theme/app_palette.dart`
- Test: `test/theme/app_palette_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_colors.dart';
import 'package:colorup/theme/app_palette.dart';

void main() {
  test('lerp interpolates and copyWith overrides', () {
    const a = AppPalette(
      win: AppColors.winLight,
      loss: AppColors.lossLight,
      muted: AppColors.mutedLight,
      border: AppColors.borderLight,
      surfaceAlt: AppColors.surfaceAltLight,
    );
    final same = a.lerp(a, 0.5);
    expect(same.win, AppColors.winLight);
    expect(a.copyWith(win: AppColors.winDark).win, AppColors.winDark);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/theme/app_palette_test.dart`
Expected: FAIL — URI for `app_palette.dart` doesn't exist.

- [ ] **Step 3: Implement `AppPalette`**

```dart
import 'package:flutter/material.dart';

/// Non-Material tokens that ride alongside [ThemeData] via [ThemeExtension].
/// Read with `Theme.of(context).extension<AppPalette>()!`.
class AppPalette extends ThemeExtension<AppPalette> {
  final Color win;
  final Color loss;
  final Color muted;
  final Color border;
  final Color surfaceAlt;

  const AppPalette({
    required this.win,
    required this.loss,
    required this.muted,
    required this.border,
    required this.surfaceAlt,
  });

  @override
  AppPalette copyWith({
    Color? win,
    Color? loss,
    Color? muted,
    Color? border,
    Color? surfaceAlt,
  }) {
    return AppPalette(
      win: win ?? this.win,
      loss: loss ?? this.loss,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      win: Color.lerp(win, other.win, t)!,
      loss: Color.lerp(loss, other.loss, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
    );
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/theme/app_palette_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_palette.dart test/theme/app_palette_test.dart
git commit -m "feat(theme): AppPalette theme extension for win/loss/muted/border tokens"
```

---

### Task 4: Text styles (`AppText`)

**Files:**
- Create: `lib/theme/app_text.dart`
- Test: `test/theme/app_text_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_text.dart';

void main() {
  test('font families map to the bundled brand fonts', () {
    expect(AppText.display.fontFamily, 'SpaceGrotesk');
    expect(AppText.title.fontFamily, 'SpaceGrotesk');
    expect(AppText.body.fontFamily, 'Inter');
    expect(AppText.label.fontFamily, 'Inter');
    expect(AppText.mono.fontFamily, 'SpaceMono');
  });

  test('mono uses tabular figures for aligned money/codes', () {
    expect(AppText.mono.fontFeatures, contains(const FontFeature.tabularFigures()));
  });

  test('textTheme is built for a given ink color', () {
    final theme = AppText.textTheme(const Color(0xFF0F172A));
    expect(theme.bodyMedium!.color, const Color(0xFF0F172A));
    expect(theme.bodyMedium!.fontFamily, 'Inter');
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/theme/app_text_test.dart`
Expected: FAIL — URI for `app_text.dart` doesn't exist.

- [ ] **Step 3: Implement `AppText`**

```dart
import 'dart:ui';
import 'package:flutter/material.dart';

/// Clean Slate type styles. Space Grotesk for display/titles, Inter for
/// body/labels, Space Mono (tabular) for money & codes.
class AppText {
  AppText._();

  static const TextStyle display =
      TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, letterSpacing: -0.5);
  static const TextStyle title =
      TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w600);
  static const TextStyle body =
      TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w400);
  static const TextStyle label =
      TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500);
  static const TextStyle mono = TextStyle(
    fontFamily: 'SpaceMono',
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  /// A [TextTheme] whose text is tinted [ink] and uses Inter for the standard
  /// text slots (titles get Space Grotesk).
  static TextTheme textTheme(Color ink) {
    return TextTheme(
      displayLarge: display.copyWith(color: ink),
      displayMedium: display.copyWith(color: ink),
      headlineSmall: title.copyWith(color: ink),
      titleLarge: title.copyWith(color: ink),
      titleMedium: title.copyWith(color: ink),
      bodyLarge: body.copyWith(color: ink),
      bodyMedium: body.copyWith(color: ink),
      bodySmall: body.copyWith(color: ink),
      labelLarge: label.copyWith(color: ink),
      labelMedium: label.copyWith(color: ink),
    );
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/theme/app_text_test.dart`
Expected: PASS (3 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_text.dart test/theme/app_text_test.dart
git commit -m "feat(theme): AppText type scale (Space Grotesk / Inter / Space Mono)"
```

---

### Task 5: Themes (`AppTheme.light` / `AppTheme.dark`)

**Files:**
- Create: `lib/theme/app_theme.dart`
- Test: `test/theme/app_theme_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_colors.dart';
import 'package:colorup/theme/app_palette.dart';
import 'package:colorup/theme/app_theme.dart';

void main() {
  test('light theme maps tokens onto ColorScheme + palette', () {
    final t = AppTheme.light;
    expect(t.brightness, Brightness.light);
    expect(t.colorScheme.primary, AppColors.accentLight);
    expect(t.scaffoldBackgroundColor, AppColors.bgLight);
    expect(t.colorScheme.surface, AppColors.surfaceLight);
    final palette = t.extension<AppPalette>()!;
    expect(palette.win, AppColors.winLight);
    expect(palette.loss, AppColors.lossLight);
  });

  test('dark theme maps tokens onto ColorScheme + palette', () {
    final t = AppTheme.dark;
    expect(t.brightness, Brightness.dark);
    expect(t.colorScheme.primary, AppColors.accentDark);
    expect(t.scaffoldBackgroundColor, AppColors.bgDark);
    final palette = t.extension<AppPalette>()!;
    expect(palette.win, AppColors.winDark);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/theme/app_theme_test.dart`
Expected: FAIL — URI for `app_theme.dart` doesn't exist.

- [ ] **Step 3: Implement `AppTheme`**

```dart
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_palette.dart';
import 'app_text.dart';

/// Builds the light and dark [ThemeData] from Clean Slate tokens.
class AppTheme {
  AppTheme._();

  static final ThemeData light = _build(
    brightness: Brightness.light,
    bg: AppColors.bgLight,
    surface: AppColors.surfaceLight,
    surfaceAlt: AppColors.surfaceAltLight,
    border: AppColors.borderLight,
    accent: AppColors.accentLight,
    onAccent: Colors.white,
    ink: AppColors.inkLight,
    muted: AppColors.mutedLight,
    win: AppColors.winLight,
    loss: AppColors.lossLight,
  );

  static final ThemeData dark = _build(
    brightness: Brightness.dark,
    bg: AppColors.bgDark,
    surface: AppColors.surfaceDark,
    surfaceAlt: AppColors.surfaceAltDark,
    border: AppColors.borderDark,
    accent: AppColors.accentDark,
    onAccent: const Color(0xFF0B0F18),
    ink: AppColors.inkDark,
    muted: AppColors.mutedDark,
    win: AppColors.winDark,
    loss: AppColors.lossDark,
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color bg,
    required Color surface,
    required Color surfaceAlt,
    required Color border,
    required Color accent,
    required Color onAccent,
    required Color ink,
    required Color muted,
    required Color win,
    required Color loss,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      surface: surface,
      onSurface: ink,
      error: loss,
      onError: Colors.white,
      outline: border,
      surfaceContainerHighest: surfaceAlt,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      textTheme: AppText.textTheme(ink),
      fontFamily: 'Inter',
      extensions: <ThemeExtension<dynamic>>[
        AppPalette(
          win: win,
          loss: loss,
          muted: muted,
          border: border,
          surfaceAlt: surfaceAlt,
        ),
      ],
    );
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/theme/app_theme_test.dart`
Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_theme.dart test/theme/app_theme_test.dart
git commit -m "feat(theme): light/dark ThemeData from Clean Slate tokens"
```

---

### Task 6: Wire themes into `app.dart` (OS-following)

**Files:**
- Modify: `lib/app.dart`
- Test: `test/app_theme_wiring_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:colorup/app.dart';
import 'package:colorup/theme/app_colors.dart';

void main() {
  testWidgets('app wires light+dark themes following the OS', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ColorUpApp()));
    await tester.pump();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.system);
    expect(app.theme!.scaffoldBackgroundColor, AppColors.bgLight);
    expect(app.darkTheme!.scaffoldBackgroundColor, AppColors.bgDark);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/app_theme_wiring_test.dart`
Expected: FAIL — `themeMode` is null / `darkTheme` is null (current app sets only `theme`).

- [ ] **Step 3: Update `lib/app.dart`**

Replace the `theme:` argument block (the `ThemeData(brightness: Brightness.dark, ...)` passed to `MaterialApp.router`) with the three theme arguments, and add the import. The full updated file:

```dart
import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/locale_provider.dart';
import 'router.dart';
import 'theme/app_theme.dart';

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
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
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
```

- [ ] **Step 4: Run the test + full suite + analyze**

Run: `flutter test test/app_theme_wiring_test.dart && flutter test && flutter analyze`
Expected: wiring test PASS; full suite green; analyze "No issues found!".

- [ ] **Step 5: Commit**

```bash
git add lib/app.dart test/app_theme_wiring_test.dart
git commit -m "feat(theme): follow OS light/dark via ThemeMode.system"
```

---

### Task 7: `ChipMark` widget

**Files:**
- Create: `lib/widgets/chip_mark.dart`
- Test: `test/widgets/chip_mark_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/widgets/chip_mark.dart';

void main() {
  testWidgets('renders at the requested size without error', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: ChipMark(
            size: 64,
            rimColor: Color(0xFF5B5BD6),
            rimAltColor: Color(0xFFC5C9F2),
            faceColor: Color(0xFF5B5BD6),
            cutColor: Color(0xFFFFFFFF),
          ),
        ),
      ),
    ));
    expect(find.byType(ChipMark), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    final size = tester.getSize(find.byType(ChipMark));
    expect(size, const Size(64, 64));
    expect(tester.takeException(), isNull);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/chip_mark_test.dart`
Expected: FAIL — URI for `chip_mark.dart` doesn't exist.

- [ ] **Step 3: Implement `ChipMark`**

```dart
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The ColorUp brand mark: an edge-spotted poker chip with an open-ring "C".
/// Colors are passed in so it works on light, dark, and the app-icon bg.
class ChipMark extends StatelessWidget {
  final double size;
  final Color rimColor;
  final Color rimAltColor;
  final Color faceColor;
  final Color cutColor;

  const ChipMark({
    super.key,
    this.size = 56,
    required this.rimColor,
    required this.rimAltColor,
    required this.faceColor,
    required this.cutColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ChipMarkPainter(
          rimColor: rimColor,
          rimAltColor: rimAltColor,
          faceColor: faceColor,
          cutColor: cutColor,
        ),
      ),
    );
  }
}

class _ChipMarkPainter extends CustomPainter {
  final Color rimColor;
  final Color rimAltColor;
  final Color faceColor;
  final Color cutColor;

  _ChipMarkPainter({
    required this.rimColor,
    required this.rimAltColor,
    required this.faceColor,
    required this.cutColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double r = size.width / 2;
    final Rect outer = Rect.fromCircle(center: center, radius: r);

    // Rim: 16 alternating wedges drawn as full pie slices.
    const int wedges = 16;
    final double sweep = (2 * math.pi) / wedges;
    for (int i = 0; i < wedges; i++) {
      final double start = -math.pi / 2 + i * sweep;
      final Paint p = Paint()..color = i.isEven ? rimColor : rimAltColor;
      canvas.drawArc(outer, start, sweep, true, p);
    }

    // Face circle covers the inner part of the wedges, leaving a spotted ring.
    final double faceR = r * 0.62;
    canvas.drawCircle(center, faceR, Paint()..color = faceColor);

    // Open-ring "C": a thick stroked arc in the cut/background color with a
    // 60-degree gap on the right, sitting on the face.
    final double cR = faceR * 0.74;
    final double gap = math.pi / 3; // 60 degrees
    final Paint cPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = faceR * 0.32
      ..color = cutColor;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: cR),
      -math.pi / 2 + gap / 2,
      2 * math.pi - gap,
      false,
      cPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ChipMarkPainter old) {
    return old.rimColor != rimColor ||
        old.rimAltColor != rimAltColor ||
        old.faceColor != faceColor ||
        old.cutColor != cutColor;
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/chip_mark_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/chip_mark.dart test/widgets/chip_mark_test.dart
git commit -m "feat(widgets): ChipMark brand mark (poker chip + open-ring C)"
```

---

### Task 8: Buttons — restyle `PrimaryButton`, add `SecondaryButton`

**Files:**
- Modify: `lib/widgets/primary_button.dart`
- Create: `lib/widgets/secondary_button.dart`
- Test: `test/widgets/buttons_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/primary_button.dart';
import 'package:colorup/widgets/secondary_button.dart';

void main() {
  testWidgets('primary button fires onPressed and disables when null',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: PrimaryButton(label: 'Go', onPressed: () => taps++),
      ),
    ));
    await tester.tap(find.text('Go'));
    expect(taps, 1);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: PrimaryButton(label: 'Off', onPressed: null),
      ),
    ));
    final FilledButton btn = tester.widget(find.byType(FilledButton));
    expect(btn.onPressed, isNull);
  });

  testWidgets('secondary button renders an outlined button', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SecondaryButton(label: 'Copy', onPressed: () {}),
      ),
    ));
    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/buttons_test.dart`
Expected: FAIL — URI for `secondary_button.dart` doesn't exist.

- [ ] **Step 3: Restyle `PrimaryButton`**

Replace `lib/widgets/primary_button.dart` with:

```dart
import 'package:flutter/material.dart';

/// Full-width accent button (Clean Slate primary action).
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const PrimaryButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
```

- [ ] **Step 4: Implement `SecondaryButton`**

```dart
import 'package:flutter/material.dart';

/// Full-width outlined button (Clean Slate secondary action).
class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const SecondaryButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final Color border = Theme.of(context).colorScheme.outline;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 13),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
```

- [ ] **Step 5: Run test + full suite + analyze**

Run: `flutter test test/widgets/buttons_test.dart && flutter test && flutter analyze`
Expected: buttons test PASS; full suite green; analyze clean.

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/primary_button.dart lib/widgets/secondary_button.dart test/widgets/buttons_test.dart
git commit -m "feat(widgets): Clean Slate primary + secondary buttons"
```

---

### Task 9: `AppCard` + `AppIconButton`

**Files:**
- Create: `lib/widgets/app_card.dart`, `lib/widgets/app_icon_button.dart`
- Test: `test/widgets/app_card_icon_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/app_card.dart';
import 'package:colorup/widgets/app_icon_button.dart';

void main() {
  testWidgets('AppCard shows its child', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(body: AppCard(child: Text('hi'))),
    ));
    expect(find.text('hi'), findsOneWidget);
  });

  testWidgets('AppIconButton fires onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: AppIconButton(child: const Text('\$'), onPressed: () => taps++),
      ),
    ));
    await tester.tap(find.text('\$'));
    expect(taps, 1);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/app_card_icon_test.dart`
Expected: FAIL — URIs don't exist.

- [ ] **Step 3: Implement `AppCard`**

```dart
import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

/// Clean Slate surface card: surface bg, hairline border, soft corners.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: child,
    );
  }
}
```

- [ ] **Step 4: Implement `AppIconButton`**

```dart
import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

/// Small bordered app-bar button holding an icon or a glyph (e.g. the
/// language globe or the currency symbol).
class AppIconButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final String? tooltip;
  const AppIconButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final Widget button = InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: palette.border),
        ),
        child: child,
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
```

- [ ] **Step 5: Run test + analyze**

Run: `flutter test test/widgets/app_card_icon_test.dart && flutter analyze`
Expected: PASS; analyze clean.

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/app_card.dart lib/widgets/app_icon_button.dart test/widgets/app_card_icon_test.dart
git commit -m "feat(widgets): AppCard + AppIconButton"
```

---

### Task 10: `AppField` (rework `LabeledField`)

**Files:**
- Modify: `lib/widgets/labeled_field.dart` (rename class to `AppField`, keep file path)
- Test: `test/widgets/app_field_test.dart`
- Check before editing: `grep -rn "LabeledField" lib` — the current users are `lib/screens/landing_screen.dart` and `lib/screens/host_screen.dart`. They are migrated in Stage 2; to keep this stage compiling, **keep a `LabeledField` alias** so existing call sites still work.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/labeled_field.dart';

void main() {
  testWidgets('AppField shows label, hint, suffix and an inline error',
      (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: AppField(
          label: 'Buy-in price',
          hint: 'What one buy-in costs',
          suffix: '\$',
          errorText: 'Enter a value',
          controller: controller,
          numeric: true,
        ),
      ),
    ));
    expect(find.text('Buy-in price'), findsOneWidget);
    expect(find.text('What one buy-in costs'), findsOneWidget);
    expect(find.text('\$'), findsOneWidget);
    expect(find.text('Enter a value'), findsOneWidget);
  });

  testWidgets('LabeledField alias still constructs', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: LabeledField(label: 'Name', controller: TextEditingController()),
      ),
    ));
    expect(find.text('Name'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/app_field_test.dart`
Expected: FAIL — `AppField` is undefined.

- [ ] **Step 3: Rework `lib/widgets/labeled_field.dart`**

Replace the whole file with:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_palette.dart';

/// Clean Slate text field: uppercase label, optional hint, optional suffix,
/// optional inline error (red ring + message). Numeric mode shows a number
/// keypad and digits-only.
class AppField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool numeric;
  final bool enabled;
  final String? hint;
  final String? suffix;
  final String? errorText;

  const AppField({
    super.key,
    required this.label,
    required this.controller,
    this.numeric = false,
    this.enabled = true,
    this.hint,
    this.suffix,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final bool hasError = errorText != null;
    final Color borderColor = hasError ? palette.loss : palette.border;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              letterSpacing: 1.0,
              fontWeight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                hint!,
                style: TextStyle(fontSize: 11, color: palette.muted),
              ),
            ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: numeric ? TextInputType.number : TextInputType.text,
            inputFormatters:
                numeric ? <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly] : null,
            style: const TextStyle(fontFamily: 'SpaceMono'),
            decoration: InputDecoration(
              filled: true,
              fillColor: theme.colorScheme.surface,
              suffixText: suffix,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: hasError ? palette.loss : theme.colorScheme.primary,
                  width: 1.5,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: borderColor),
              ),
            ),
          ),
          if (hasError)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                errorText!,
                style: TextStyle(fontSize: 11, color: palette.loss),
              ),
            ),
        ],
      ),
    );
  }
}

/// Back-compat alias for existing call sites (migrated to [AppField] in Stage 2).
class LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool numeric;
  final bool enabled;
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.numeric = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return AppField(
      label: label,
      controller: controller,
      numeric: numeric,
      enabled: enabled,
    );
  }
}
```

- [ ] **Step 4: Run test + full suite + analyze**

Run: `flutter test test/widgets/app_field_test.dart && flutter test && flutter analyze`
Expected: field test PASS; full suite green (existing screens still compile via the alias); analyze clean.

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/labeled_field.dart test/widgets/app_field_test.dart
git commit -m "feat(widgets): AppField (label/hint/suffix/error) with LabeledField alias"
```

---

### Task 11: `AppMotion`

**Files:**
- Create: `lib/theme/app_motion.dart`
- Test: `test/theme/app_motion_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_motion.dart';

void main() {
  testWidgets('of() returns zero duration when Reduce Motion is on',
      (tester) async {
    late Duration reduced;
    late Duration normal;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) {
          normal = AppMotion.of(context, AppMotion.base);
          return MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(builder: (c) {
              reduced = AppMotion.of(c, AppMotion.base);
              return const SizedBox();
            }),
          );
        },
      ),
    ));
    expect(normal, AppMotion.base);
    expect(reduced, Duration.zero);
  });

  test('duration tokens are ordered fast < base < slow', () {
    expect(AppMotion.fast < AppMotion.base, isTrue);
    expect(AppMotion.base < AppMotion.slow, isTrue);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/theme/app_motion_test.dart`
Expected: FAIL — URI for `app_motion.dart` doesn't exist.

- [ ] **Step 3: Implement `AppMotion`**

```dart
import 'package:flutter/material.dart';

/// Shared motion tokens. Durations honor the OS "Reduce Motion" setting via
/// [of]: when animations are disabled it returns [Duration.zero] so callers
/// can stay one-liners.
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 120);
  static const Duration base = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 320);
  static const Curve curve = Curves.easeOutCubic;

  static Duration of(BuildContext context, Duration d) {
    final bool reduce =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return reduce ? Duration.zero : d;
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/theme/app_motion_test.dart`
Expected: PASS (2 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_motion.dart test/theme/app_motion_test.dart
git commit -m "feat(theme): AppMotion tokens + Reduce-Motion helper"
```

---

### Task 12: `AppHaptics`

**Files:**
- Create: `lib/theme/app_haptics.dart`
- Test: `test/theme/app_haptics_test.dart`

Note: Flutter core `HapticFeedback` only exposes impact + selection (no notification success/warning), so `success`/`warning` are approximated with stacked core impacts. A richer package can replace the bodies later without changing call sites.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<MethodCall> calls = <MethodCall>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call);
      return null;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('select() triggers a selection-click haptic', () async {
    await AppHaptics.select();
    expect(calls.single.arguments, 'HapticFeedbackType.selectionClick');
  });

  test('commit() triggers a medium impact', () async {
    await AppHaptics.commit();
    expect(calls.single.arguments, 'HapticFeedbackType.mediumImpact');
  });

  test('success() fires two impacts', () async {
    await AppHaptics.success();
    expect(calls.length, 2);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/theme/app_haptics_test.dart`
Expected: FAIL — URI for `app_haptics.dart` doesn't exist.

- [ ] **Step 3: Implement `AppHaptics`**

```dart
import 'package:flutter/services.dart';

/// Semantic haptics. Core Flutter exposes only impact + selection, so
/// [success]/[warning] are approximated by stacking core impacts. Call sites
/// stay semantic (`AppHaptics.commit()`), so the bodies can be swapped for a
/// richer package later.
class AppHaptics {
  AppHaptics._();

  /// Light taps: buttons, toggles, keypad, tab/sheet selection.
  static Future<void> select() => HapticFeedback.selectionClick();

  /// Something arrived (a guest joined/submitted, QR resolved).
  static Future<void> arrive() => HapticFeedback.lightImpact();

  /// Committing an action: Create room, Settle, Submit.
  static Future<void> commit() => HapticFeedback.mediumImpact();

  /// Positive resolution: chips balanced, settlement complete, share saved.
  static Future<void> success() async {
    await HapticFeedback.lightImpact();
    await Future<void>.delayed(const Duration(milliseconds: 90));
    await HapticFeedback.lightImpact();
  }

  /// Problem: off-by-N override, Wi-Fi drop, validation error.
  static Future<void> warning() async {
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 110));
    await HapticFeedback.lightImpact();
  }
}
```

- [ ] **Step 4: Run test + full suite + analyze**

Run: `flutter test test/theme/app_haptics_test.dart && flutter test && flutter analyze`
Expected: haptics test PASS; full suite green; analyze "No issues found!".

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_haptics.dart test/theme/app_haptics_test.dart
git commit -m "feat(theme): AppHaptics semantic helpers"
```

---

## Stage-end verification

- [ ] Run the full gate: `flutter analyze && flutter test`
  Expected: "No issues found!" and all tests green.
- [ ] Tell the user the foundation is ready and they can rebuild in Xcode (dark mode for interim, since screens migrate in Stage 2).

---

## Self-Review

**Spec coverage (backlog "Locked decisions (foundation)" + motion-haptics spec):**
- Direction Clean Slate light + dark, follow OS → Tasks 2–6. ✓
- Full token table (bg/surface/surfaceAlt/border/accent/ink/muted/win/loss, light+dark) → Task 2 + Task 5 (ColorScheme) + Task 3 (AppPalette for non-Material tokens). ✓
- Type: Space Grotesk / Inter / mono tabular → Tasks 1, 4. ✓
- Components: primary button, secondary/outline button, field, card, app-bar icon buttons → Tasks 8, 9, 10. ✓
- Mark: edge-spot chip + open-ring "C" → Task 7. ✓
- Motion vocabulary + Reduce Motion → Task 11. ✓
- Haptic vocabulary (selection/light/medium core; success/warning approximated) → Task 12. ✓

**Gaps / deferred (correctly out of this stage):** wiring motion/haptics into screens (Stage 8); component *theming* of Material defaults beyond what custom widgets cover (screens use the custom widgets directly in Stage 2); golden tests (skipped — fragile).

**Placeholder scan:** none — every step has full code/commands.

**Type consistency:** `AppColors.*` names reused verbatim in Tasks 3/5; `AppPalette` fields (win/loss/muted/border/surfaceAlt) consistent across Tasks 3/5/9/10; `AppText` family strings ('SpaceGrotesk'/'Inter'/'SpaceMono') match pubspec families in Task 1; `ChipMark` ctor params match its test; `AppField` params match its test; `AppHaptics` method names match its test.
