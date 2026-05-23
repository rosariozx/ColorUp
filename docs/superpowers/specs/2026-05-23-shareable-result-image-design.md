# ColorUp — shareable settlement image

**Status:** Design approved 2026-05-23.

## Problem

Players leave a poker session at different times. Someone who cashes out and goes home is off the host's WiFi by the time the host settles, so their phone can no longer reach the embedded server — they never see the result. The session still settles once, at the end, with everyone included (a leaver freezes their numbers when they submit before leaving, and conservation still holds). The gap is purely **delivering the result to people who are no longer on the LAN.**

Because the architecture is no-cloud / LAN-only, the only way to reach someone who has left is **out-of-band** (the host messages them). The most WeChat-native form for that is a **shareable result image** the host saves or sends, rather than pasted text.

## Scope

In scope:
- A host-side "Share result" action on the settlement screen that renders the whole-table settlement as a single PNG and opens the native share sheet (which provides Save Image + WeChat/Messages/etc.).
- A purpose-built off-screen share-card widget (dark theme).
- iOS Photo Library add permission.
- i18n for the new strings (en + zh), respecting the host's current locale.

Explicitly out of scope (YAGNI):
- Per-player images.
- Browser-side image generation for still-present players (they keep using the live result page that auto-loads on settle, or screenshot it).
- Provisional net shown to a player at submit time.
- Capturing player contact handles.
- Changes to the settlement model, conservation logic, or the room/HTTP layers.

## Non-goals / unchanged behavior

- Settlement remains a single end-of-session computation including all submitted players.
- Still-present players continue to auto-receive the result via the existing 5-second status poll → `/r/<code>/result`.
- The existing "Copy as text" button stays as a secondary fallback.

## Design

### Component 1 — `ResultShareCard` widget

New file: `lib/widgets/result_share_card.dart`.

A non-interactive, export-oriented `StatelessWidget` rendered off-screen (never shown in the live tree). Fixed logical width (`_cardWidth = 360`), height driven by content. Dark theme matching the app palette (`#0B0D10` background, `#161A1F` surfaces, `#F59E0B` accent, `#E7EAEE` text).

Layout, top to bottom:
- "ColorUp" wordmark (accent color).
- Room code line: `t.resultRoomLabel(code)`.
- Config summary: `t.configSummary(startingAmount, chipsPerUnit, symbol.glyph)`.
- Adjustment note (italic, muted) if `adjustmentChips != null`: `t.adjustmentNote(adjustmentChips)`.
- One block per player (sorted by net desc, same order as the on-screen result): name + signed net (green/red/muted), then indented "receives X from Y" / "pays X to Y" lines.
- Footer: `t.shareCardFooter` (e.g., "Settled with ColorUp").

**Inputs:** the same `_CardData` list the result screen already builds (name, netMoney, paying, receiving) plus room code, currency symbol, config numbers, and `adjustmentChips`. To avoid duplicating the build logic in two places, extract the per-player card derivation into a small pure helper.

New file: `lib/services/result_view.dart`:
```dart
class ResultCardData {
  final String name;
  final double netMoney;
  final List<Transfer> paying;
  final List<Transfer> receiving;
  const ResultCardData({
    required this.name,
    required this.netMoney,
    required this.paying,
    required this.receiving,
  });
}

List<ResultCardData> buildResultCards(Room room) { ... }
```
`buildResultCards` filters active (submission != null && !markedAbsent), computes `netMoney = ((remaining - buyIns*starting) / chipsPerUnit * 100).round() / 100`, partitions transfers into paying/receiving, and sorts by net descending. Both `HostResultScreen` and `ResultShareCard` consume this — removing the long-standing duplication between the screen and the embedded server's `_resultViewModel` (the server can also adopt it in a follow-up, but that is not required here).

### Component 2 — image capture + share

On `HostResultScreen`, add a **"Share result"** `FilledButton` (primary action) above the existing "Copy as text" `OutlinedButton`.

Tap handler `_shareImage()`:
1. Build a `ResultShareCard` from the current room.
2. Render to PNG via `screenshot` package: `ScreenshotController().captureFromWidget(card, pixelRatio: 3.0, context: context)`. `captureFromWidget` renders a widget that is NOT in the tree, so no off-screen `Offstage`/`Overlay` plumbing is needed. Passing `context` lets the captured widget inherit `Theme`/`Localizations`/`Directionality`.
3. Write bytes to a temp file: `${(await getTemporaryDirectory()).path}/colorup-<code>.png`.
4. Share: `Share.shareXFiles([XFile(path)], text: t.shareCardCaption(code))`.
5. Wrap in try/catch; on failure show an inline `SnackBar` with a generic localized error. Guard `mounted` across the awaits.

`captureFromWidget` needs the widget to carry its own `MediaQuery`/`Directionality`/`Localizations`. The `screenshot` package wraps the widget in those when `context` is provided. The card itself reads `AppLocalizations.of(context)` — so it must be captured with a context that has the localizations delegate (the result screen's context qualifies).

### Component 3 — dependencies & platform config

`pubspec.yaml` additions:
```yaml
  screenshot: ^3.0.0
  share_plus: ^10.1.4
```
(Exact patch versions per `pub` resolution; accept what resolves under the caret.)

`path_provider` is already transitively available via `shared_preferences`; add it explicitly so the import is first-party:
```yaml
  path_provider: ^2.1.5
```

iOS `ios/Runner/Info.plist` — add:
```xml
<key>NSPhotoLibraryAddUsageDescription</key>
<string>ColorUp saves the settlement image to your photo library when you choose Save Image.</string>
```
Without this key, iOS terminates the app the instant the user taps "Save Image" from the share sheet.

Android: sharing a temp file via `share_plus` needs no extra permission (it uses a FileProvider internally). Saving via the share sheet likewise needs none on modern Android. No manifest change required.

### Component 4 — i18n

New ARB keys (en + zh), respecting the host's current locale (the card is a Flutter widget):
- `buttonShareResult` → "Share result" / "分享结果"
- `shareCardFooter` → "Settled with ColorUp" / "由 ColorUp 结算"
- `shareCardCaption` (param `code`) → "ColorUp settlement · room {code}" / "ColorUp 结算 · 房间 {code}" — used as the share-sheet text alongside the image
- `shareFailed` → "Couldn't create the image. Try again." / "无法生成图片,请重试。"

These live only in `app_en.arb` / `app_zh.arb` (host UI). The player-facing `web_i18n.dart` is untouched — players don't generate images.

## Data flow

```
HostResultScreen.build
  └─ buildResultCards(room)         // pure, lib/services/result_view.dart
       ├─ on-screen PlayerCards (existing display)
       └─ _shareImage()
            └─ ResultShareCard(cards, room meta)   // lib/widgets/result_share_card.dart
                 └─ ScreenshotController.captureFromWidget(...)  // PNG bytes
                      └─ temp file (path_provider)
                           └─ Share.shareXFiles(...)  // share_plus → OS share sheet
```

## Testing

- `test/result_view_test.dart` (new): unit tests for `buildResultCards` — net rounding, paying/receiving partition, sort order, absent/no-submission exclusion. Pure function, no widgets.
- `test/result_share_card_test.dart` (new): widget test pumping `ResultShareCard` wrapped in `MaterialApp` with localizations; assert player names, signed nets, and a "pays/receives" line render. Does not assert pixels.
- Image-bytes smoke test is optional and environment-sensitive (capture needs a render surface); skip in CI rather than write a flaky test. The widget test plus manual on-device verification cover it.
- All existing tests must continue to pass.

Manual verification (added to the implementation plan's device task):
- Settle a room; tap "Share result"; confirm a dark settlement card image appears in the iOS share sheet.
- Choose "Save Image" → confirm it lands in Photos and the permission prompt used the new usage string.
- Share to a chat app (WeChat/Messages) → confirm the image is legible (3× crisp) and shows every player's net + transfers.
- Repeat with the host locale set to 中文 → card text is Chinese.
- Long roster (5+ players) → card grows tall and captures fully (not clipped to screen height).

## Files

New:
- `lib/services/result_view.dart`
- `lib/widgets/result_share_card.dart`
- `test/result_view_test.dart`
- `test/result_share_card_test.dart`

Modified:
- `pubspec.yaml` — `screenshot`, `share_plus`, `path_provider`
- `lib/l10n/app_en.arb`, `lib/l10n/app_zh.arb` — 4 new keys
- `lib/screens/host_result_screen.dart` — adopt `buildResultCards`, add "Share result" button + `_shareImage`
- `ios/Runner/Info.plist` — `NSPhotoLibraryAddUsageDescription`

## Risks / notes

- **Off-screen capture correctness:** `captureFromWidget` is the supported path for rendering a not-in-tree widget; the main pitfall is missing inherited widgets (Theme/Localizations/Directionality), mitigated by passing `context`. If text renders unstyled or throws a localizations lookup error, the card must be wrapped in the needed inherited widgets explicitly.
- **Theme legibility in chat:** dark card chosen to match brand; if it reads poorly in WeChat previews we can add a light variant later (single theme swap on the card). Not in this scope.
- **`buildResultCards` adoption:** the embedded server's `_resultViewModel` has the same math; this spec extracts the helper for the Flutter side and lets the screen + share card share it. Migrating the server to the same helper is a sensible follow-up but is out of scope to keep this change focused.
