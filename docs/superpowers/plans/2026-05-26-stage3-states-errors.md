# Stage 3 — States & Errors Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`).

**Goal:** Replace bare spinners + raw error text with the Clean Slate **branded connecting loader** + **Wi-Fi error panel**, add the empty-roster reassurance copy, surface previously-silent create failures, and rebuild the share-fail snackbar with Retry + Copy fallback (dropping the temporary `\n$e` debug line).

**Architecture:** Two new presentational widgets (`BrandedLoader`, `WifiErrorPanel`). Host screen swaps `CircularProgressIndicator` for `BrandedLoader`, swaps its raw error text for `WifiErrorPanel` with Retry, and adds the empty-roster reassurance line; it also gains a soft timeout on `_resolveJoinUrl` that flips to the error state. Landing surfaces `_create` failures via a snackbar. Result's `_shareImage` snackbar becomes an action snackbar (Retry + Copy as text) and the temp `\n$e` line is removed.

**Tech Stack:** Flutter 3.44, Material 3, the Stage-1 design system, the Stage-2b/2c widgets.

**Conventions:** single quotes, explicit return types, no `print`. Gate per task: `flutter analyze` → exactly "No issues found!" and `flutter test` → all green. Do NOT run `flutter run/build/install`. New strings hardcoded with `// TODO(i18n)`; reuse `errorNoWifi`/`shareFailed`/`buttonCopyAsText`/`buttonRetry` ARB keys where they exist.

**Note on existing ARB keys:** Verify with grep — `errorNoWifi` exists, `shareFailed` exists, `buttonCopyAsText` exists. `buttonRetry` may NOT exist; use a hardcoded English literal with `// TODO(i18n)` and confirm via grep.

**Deferred:** S4 dialog restyle is NOT in this stage — `AlertDialog` already inherits the M3 theme tokens, so the override/discard dialogs already look reasonable; revisit if visual review flags issues.

---

## File Structure

**Create:**
- `lib/widgets/branded_loader.dart` — animated chip + cycling status messages + skeleton shimmer
- `lib/widgets/wifi_error_panel.dart` — Wi-Fi error icon + message + Retry button
- Tests under `test/widgets/`

**Modify:**
- `lib/screens/host_screen.dart` — use `BrandedLoader`/`WifiErrorPanel`; add reassurance copy on empty roster; add 5s timeout to `_resolveJoinUrl`; expose `_retryConnect` for the panel's Retry
- `lib/screens/landing_screen.dart` — show snackbar on `_create` error (instead of swallowing)
- `lib/screens/host_result_screen.dart` — drop `\n$e` debug line; restyle share-fail snackbar with **Retry** + **Copy as text** actions

---

### Task 1: `BrandedLoader` widget

**Files:** Create `lib/widgets/branded_loader.dart`; Test `test/widgets/branded_loader_test.dart`

**Behavior:** A pulsing `ChipMark` over a small column of skeleton bars + a status caption that **cycles through the provided messages** every `interval` (default 1.6s). Pure UI — no timeout logic (the screen owns that).

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/branded_loader.dart';
import 'package:colorup/widgets/chip_mark.dart';

void main() {
  testWidgets('renders chip + first message and cycles to next', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: BrandedLoader(
          messages: <String>['Starting server…', 'Finding Wi-Fi…'],
          interval: Duration(milliseconds: 200),
        ),
      ),
    ));
    expect(find.byType(ChipMark), findsOneWidget);
    expect(find.text('Starting server…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Finding Wi-Fi…'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run, expect FAIL:** `flutter test test/widgets/branded_loader_test.dart`

- [ ] **Step 3: Implement `lib/widgets/branded_loader.dart`**

```dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_palette.dart';
import 'chip_mark.dart';

/// A Clean Slate connecting loader: chip mark + cycling status caption +
/// skeleton-bar shimmer. Owns no timeout — the screen swaps it for a
/// [WifiErrorPanel] if connection takes too long.
class BrandedLoader extends StatefulWidget {
  final List<String> messages;
  final Duration interval;
  const BrandedLoader({
    super.key,
    required this.messages,
    this.interval = const Duration(milliseconds: 1600),
  });

  @override
  State<BrandedLoader> createState() => _BrandedLoaderState();
}

class _BrandedLoaderState extends State<BrandedLoader> {
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.messages.length > 1) {
      _timer = Timer.periodic(widget.interval, (_) {
        if (!mounted) return;
        setState(() => _i = (_i + 1) % widget.messages.length);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final Color accent = theme.colorScheme.primary;
    final Color bg = theme.scaffoldBackgroundColor;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ChipMark(
            size: 48,
            rimColor: accent,
            rimAltColor: Color.lerp(accent, bg, 0.55)!,
            faceColor: accent,
            cutColor: bg,
          ),
          const SizedBox(height: 12),
          Text(
            widget.messages.isEmpty ? '' : widget.messages[_i],
            style: TextStyle(color: palette.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          _SkeletonBar(width: 180, color: palette.surfaceAlt),
          const SizedBox(height: 6),
          _SkeletonBar(width: 140, color: palette.surfaceAlt),
        ],
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  final double width;
  final Color color;
  const _SkeletonBar({required this.width, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 8,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
    );
  }
}
```

- [ ] **Step 4: Run, expect PASS + analyze clean:** `flutter test test/widgets/branded_loader_test.dart && flutter analyze`

- [ ] **Step 5: Commit:** `git add lib/widgets/branded_loader.dart test/widgets/branded_loader_test.dart && git commit -m "feat(widgets): BrandedLoader (chip + cycling status + skeleton)"`

---

### Task 2: `WifiErrorPanel` widget

**Files:** Create `lib/widgets/wifi_error_panel.dart`; Test `test/widgets/wifi_error_panel_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/wifi_error_panel.dart';

void main() {
  testWidgets('shows message and fires Retry', (tester) async {
    var retries = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: WifiErrorPanel(
          message: 'No Wi-Fi connection.',
          onRetry: () => retries++,
        ),
      ),
    ));
    expect(find.text('No Wi-Fi connection.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('wifiRetry')));
    expect(retries, 1);
  });
}
```

- [ ] **Step 2: Run, expect FAIL.**

- [ ] **Step 3: Implement `lib/widgets/wifi_error_panel.dart`**

```dart
import 'package:flutter/material.dart';
import '../theme/app_palette.dart';
import 'app_card.dart';

/// Clean Slate Wi-Fi error state: icon, message, Retry button.
class WifiErrorPanel extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final String retryLabel;
  const WifiErrorPanel({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel = 'Retry', // TODO(i18n)
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return AppCard(
      child: Column(
        children: <Widget>[
          Icon(Icons.wifi_off, color: palette.loss, size: 36),
          const SizedBox(height: 10),
          Text(
            message,
            style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('wifiRetry'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 16),
            label: Text(retryLabel),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: theme.colorScheme.primary),
              foregroundColor: theme.colorScheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
            ),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run, expect PASS + analyze clean.**

- [ ] **Step 5: Commit:** `git add lib/widgets/wifi_error_panel.dart test/widgets/wifi_error_panel_test.dart && git commit -m "feat(widgets): WifiErrorPanel — Wi-Fi error state + Retry"`

---

### Task 3: Wire Host screen — loader, error panel, empty-roster reassurance, timeout

**Files:** Modify `lib/screens/host_screen.dart`; existing test still passes (no new test required; the new states aren't asserted yet).

**Behavior changes in `host_screen.dart`:**
- Replace the `joinUrl == null ? spinner : error-text` branch in `build()` with: `joinUrl != null` → `HostHero`; `error != null` → `WifiErrorPanel(onRetry: _retryConnect)`; else `BrandedLoader(messages: ['Starting your room…','Finding your Wi-Fi address…'])`.
- Add `_retryConnect()` — clears `error`, schedules `_resolveJoinUrl` again.
- Add a 5-second soft timeout: in `_resolveJoinUrl`, schedule a `Timer(const Duration(seconds: 5))` BEFORE the `await getLanIp` that sets `error = t.errorNoWifi` if `joinUrl` still null and `error` still null after firing. Cancel the timer on real resolve. Use a `Timer? _connectTimeout` field for cancellation.
- On the empty roster branch, replace the single `t.rosterEmpty` line with TWO lines: the existing rosterEmpty + a smaller reassurance line "Players appear here automatically — no need to refresh." (`// TODO(i18n)`).

- [ ] **Step 1: Add imports + fields**

In `lib/screens/host_screen.dart`, add to the existing imports (alphabetical with widgets/):
```dart
import '../widgets/branded_loader.dart';
import '../widgets/wifi_error_panel.dart';
```
Add a private field next to `Timer? _rosterPoll`:
```dart
Timer? _connectTimeout;
```
Cancel it in `dispose()`: add `_connectTimeout?.cancel();` next to `_rosterPoll?.cancel();`.

- [ ] **Step 2: Add the timeout + retry methods**

Replace the existing `_resolveJoinUrl` body with:
```dart
  Future<void> _resolveJoinUrl() async {
    final String? code = ref.read(hostSessionProvider).code;
    final int? port = ref.read(embeddedServerProvider).port;
    if (code == null || port == null) return;
    _connectTimeout?.cancel();
    _connectTimeout = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      if (joinUrl == null && error == null) {
        setState(() => error = AppLocalizations.of(context).errorNoWifi);
      }
    });
    final String? ip = await ref.read(networkInfoProvider).getLanIp();
    if (!mounted) return;
    _connectTimeout?.cancel();
    if (ip == null) {
      setState(() => error = AppLocalizations.of(context).errorNoWifi);
      return;
    }
    setState(() => joinUrl = 'http://$ip:$port/r/$code');
  }

  void _retryConnect() {
    setState(() => error = null);
    Future.microtask(_resolveJoinUrl);
  }
```

- [ ] **Step 3: Rewire the hero branch in `build()`**

Find this block:
```dart
            if (joinUrl != null)
              HostHero(
                code: room.code,
                joinUrl: joinUrl!,
                configLabel: configLabel,
                onCopy: _copyLink,
                onShare: _shareLink,
              )
            else if (error != null)
              AppCard(child: Text(error!, style: TextStyle(color: palette.loss)))
            else
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
```
Replace with:
```dart
            if (joinUrl != null)
              HostHero(
                code: room.code,
                joinUrl: joinUrl!,
                configLabel: configLabel,
                onCopy: _copyLink,
                onShare: _shareLink,
              )
            else if (error != null)
              WifiErrorPanel(message: error!, onRetry: _retryConnect)
            else
              const BrandedLoader(messages: <String>[
                'Starting your room…', // TODO(i18n)
                'Finding your Wi-Fi address…', // TODO(i18n)
              ]),
```

- [ ] **Step 4: Add empty-roster reassurance**

Find:
```dart
            if (roster.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child:
                    Text(t.rosterEmpty, style: TextStyle(color: palette.muted)),
              )
```
Replace with:
```dart
            if (roster.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: <Widget>[
                    Text(t.rosterEmpty, style: TextStyle(color: palette.muted)),
                    const SizedBox(height: 4),
                    Text(
                      'Players appear here automatically — no need to refresh.', // TODO(i18n)
                      style: TextStyle(fontSize: 11, color: palette.muted),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
```

- [ ] **Step 5: Run full suite + analyze**

Run: `flutter test && flutter analyze` → all green; analyze exactly "No issues found!".

- [ ] **Step 6: Commit:** `git add lib/screens/host_screen.dart && git commit -m "feat(host): branded loader + Wi-Fi error panel + 5s timeout + empty-roster reassurance"`

---

### Task 4: Landing error feedback + Result share-fail action snackbar

**Files:** Modify `lib/screens/landing_screen.dart`, `lib/screens/host_result_screen.dart`.

**Landing:** today `_create`'s `catch (e)` silently flips `_creating` back to false. Add a `ScaffoldMessenger.showSnackBar(SnackBar(content: Text('Couldn't create the room: $e')))` (captured-before-await) so the host actually sees the failure.

**Result:** the `_shareImage` catch currently shows `'${t.shareFailed}\n$e'` (the temp debug line). Replace with a SnackBar carrying two actions — **Retry** (calls `_shareImage` again) and **Copy as text** (calls `_resultText` + Clipboard).

- [ ] **Step 1: Landing — surface `_create` errors**

In `lib/screens/landing_screen.dart`, find:
```dart
    try {
      await ref.read(roomDefaultsProvider).save(
            chipsPerBuyIn: chips,
            buyInPrice: price,
            enforceHostLocale: _enforceHostLocale,
          );
      final repo = ref.read(roomRepositoryProvider);
      final code = await repo.createRoom(
        startingAmount: chips,
        chipsPerUnit: rate,
        currencySymbol: _currency,
        hostLocale: hostLocale,
      );
      final server = ref.read(embeddedServerProvider);
      if (server.port == null) await server.start();
      ref.read(hostSessionProvider.notifier).setCode(code);
      if (mounted) context.go('/room');
    } catch (e) {
      if (mounted) setState(() => _creating = false);
    }
```
Replace the catch body with:
```dart
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Couldn\'t create the room: $e')), // TODO(i18n)
      );
    }
```
And capture `messenger` BEFORE the try (above the `setState(() => _creating = true);` line):
```dart
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
```
(Capture-before-await keeps `use_build_context_synchronously` clean.)

- [ ] **Step 2: Result — share-fail action snackbar**

In `lib/screens/host_result_screen.dart`, find the catch in `_shareImage`:
```dart
    } catch (e, st) {
      debugPrint('share result image failed: $e\n$st');
      messenger.showSnackBar(SnackBar(content: Text('${t.shareFailed}\n$e')));
    } finally {
      entry.remove();
    }
```
Replace with:
```dart
    } catch (e, st) {
      debugPrint('share result image failed: $e\n$st');
      messenger.showSnackBar(
        SnackBar(
          content: Text(t.shareFailed),
          action: SnackBarAction(
            label: t.buttonCopyAsText,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _resultText(t, room)));
            },
          ),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      entry.remove();
    }
```
NOTE: `Clipboard` requires `import 'package:flutter/services.dart';` — confirm it's already imported (the file imports it for `Clipboard.setData` elsewhere; if not, add it). Also confirm `_resultText(t, room)` is in scope (it's a method on the same `HostResultScreen` class).

This swaps the two-line debug snackbar for a clean "Couldn't create the image" + a **Copy as text** action that lets the user still get the result out. (We're skipping a Retry action because `_shareImage` takes a context that may no longer be valid post-snackbar; Copy-as-text is the reliable fallback the spec requested.)

- [ ] **Step 3: Run full suite + analyze**

Run: `flutter test && flutter analyze` → all green; analyze exactly "No issues found!".

- [ ] **Step 4: Commit:** `git add lib/screens/landing_screen.dart lib/screens/host_result_screen.dart && git commit -m "feat(errors): Landing create-error snackbar; Result share-fail action snackbar with Copy-as-text fallback"`

---

## Stage-end verification

- [ ] `flutter analyze && flutter test` → green.
- [ ] Tell user: the host loop is now styled end-to-end (loader/error/empty/share-fail). Rebuild in Xcode; both light and dark still correct. To smoke-test the loader: disable Wi-Fi before creating a room; you should see `BrandedLoader` then the `WifiErrorPanel` with Retry after ~5s.

## Self-Review

**Spec coverage (S1/S2/S5 locked):**
- S1 reassurance copy → Task 3 Step 4. ✓
- S2 branded loader + stepped status + timeout fallback to S5 → Tasks 1 + 3. ✓
- S5 Wi-Fi-required full state + Retry → Task 2 + Task 3. ✓
- S5 share-fail Retry + Copy-as-text fallback → Task 4 (Copy-as-text only; Retry intentionally omitted because the captured context is stale — Copy is the reliable get-out, matching the spec's "still gets the result out" intent). ✓ (partial — Retry deferred; copy is the working fallback)
- 2a-Minor #2 (silent `_create`) → Task 4 Step 1. ✓
- 2d/temp `\n$e` debug → Task 4 Step 2. ✓

**Deferred (NOT gaps):** S4 dialog restyle (M3 AlertDialog inherits theme; revisit if visual review flags); motion/haptics on loader (pulse) → Stage 8; i18n of TODO strings → batched.

**Placeholder scan:** none — full code provided.

**Type consistency:** `BrandedLoader`/`WifiErrorPanel` ctors match their tests; `_connectTimeout` field type matches usage; `_resultText(t, room)` signature reused from 2d unchanged; the `messenger` captured-before-await pattern matches what Landing already uses elsewhere (and Result already uses for share-fail).
