# ColorUp — Design Spec

**Date:** 2026-05-21
**Status:** Approved (v2 — Flutter / local-network architecture)

> **v2 note:** This spec was originally written for a Next.js + Vercel + Upstash architecture. After deciding that (a) the data is genuinely ephemeral and (b) China access for cloud-hosted apps is unreliable, we pivoted to a cross-platform native host app with an embedded HTTP server and zero cloud dependency. The data model, user flows, and settlement algorithm are unchanged. The previous version is preserved in git history.

## Summary

ColorUp settles a casual Texas Hold'em session: each player enters their buy-in count and remaining chips, and the app returns a minimized list of who pays whom in real money. Goal: minimize both the math effort and the number of money transfers a friend group has to do after a game night.

The name comes from the poker term *color up* — the end-of-session ritual where small chips are exchanged for larger ones before cashing out.

## Goals & Non-Goals

**Goals**
- One person at the table (the host) runs the app on their phone. Other players connect over local WiFi from any browser — no install required for them.
- Settle 10–12 players in seconds with a clean, copy-pasteable result.
- Works fully offline / behind firewalls / in regions where cloud apps are unreliable (notably mainland China). The entire app is self-contained on the host's phone.
- Cross-platform: iOS and Android, single codebase.

**Non-Goals**
- Real-money handling (Venmo/WeChat Pay integration). Output is a textual transfer list; humans send the actual money.
- Hand-by-hand tracking, blind structure, tournament management.
- Authentication / persistent user identity / cross-session history.
- Cloud sync. The host's phone is the sole source of truth for the session.

## Architecture

**Stack:** Flutter (iOS + Android), single Dart codebase. Host app embeds a `shelf`-based HTTP server bound to the device's LAN IP. State lives in a single in-memory `Room` object guarded by a Dart `Mutex`. Player UI is plain HTML/CSS/JS bundled as Flutter assets and served by the embedded server — players need only a phone browser, no install.

```
+-----------------------------+        +-----------------------------+
|  Host phone (iOS/Android)   |        |  Player phone (any browser) |
|                             |        |                             |
|  Flutter UI (host screens)  |        |  Loads HTML over LAN HTTP   |
|  +-----------------------+  |        |  +-----------------------+  |
|  | shelf HTTP server     |<------LAN-->| fetch() to host's IP  |  |
|  |   - serves static     |  |        |                          |
|  |     player UI         |  |        +-----------------------------+
|  |   - JSON API routes   |  |
|  +-----------------------+  |        Players never install anything.
|  |                       |  |        They scan a QR on the host's
|  |  In-memory Room state |  |        screen, browser opens the LAN URL.
|  |  (guarded by Mutex)   |  |
|  +-----------------------+  |
+-----------------------------+
```

**HTTP endpoints** (served by the embedded server on the host phone):

- `GET  /`                       — landing redirect (or shows minimal join form if no room)
- `GET  /r/<code>`               — player join + submit page (HTML)
- `GET  /r/<code>/result`        — public result page (HTML)
- `GET  /r/<code>/status`        — JSON snapshot for poll
- `POST /api/join`               — `{code, name}` → adds player
- `POST /api/submit`             — `{code, name, buyInCount, remainingChips}`
- `POST /api/mark-absent`        — `{code, name}` (host-only; same-LAN trust)
- `POST /api/settle`             — `{code, override?}` (host-only)
- Static asset routes: `/static/player.js`, `/static/player.css`

**Host-only endpoints:** `mark-absent` and `settle` are intended to be called only by the host's own Flutter UI, not the player web UI. Since everything runs in-process, the host calls these via direct Dart function calls (the room repository), not via HTTP. They exist on the HTTP server only for symmetry and testing; in production builds, only the host's Flutter code triggers them.

**Concurrency:** all state mutations go through `roomRepo.withLock(() async { ... })`, backed by the `mutex` package (single-isolate, well-suited for ~10-12 concurrent HTTP requests). Replaces the Redis-lock pattern from v1 with the same serialization guarantee.

**Persistence:** in-memory only. Closing the app or backgrounding past iOS's grace period ends the session. The data is genuinely transient (settle once, paste the result, never look at it again) so this is acceptable.

**Discovery / "Hosting URL":** at room creation, the app fetches the device's LAN IP via the `network_info_plus` package and renders a QR code containing `http://<lan-ip>:<port>/r/<code>`. Players scan, their browser opens. No DNS, no mDNS for v1 (could add later for nicer URLs).

**Background execution caveat:** iOS aggressively suspends backgrounded apps. The embedded server dies when the host leaves the app. We mitigate via:
- A persistent "Server running — keep this app open" banner on the host UI.
- `wakelock_plus` to prevent screen lock while the app is foregrounded.
- If the host accidentally backgrounds the app: server stops, players see network errors when they retry, host taps back into the app and the server resumes. State survives because the app process survives (until iOS eventually kills it).

## Data Model

Identical to v1 conceptually; expressed in Dart.

```dart
class Room {
  final String code;                  // "4729" — 4 random digits
  final DateTime createdAt;
  RoomStatus status;                  // open | settled
  final RoomConfig config;
  final List<Player> players;
  Settlement? settlement;
}

class RoomConfig {
  final int startingAmount;           // chips per buy-in, e.g. 1000
  final int chipsPerUnit;             // chips per 1 unit of money, e.g. 50
  final CurrencySymbol currencySymbol;
  final List<ChipDenomination>? chipDenominations;  // Phase 2
}

class Player {
  final String name;                  // unique within room (case-insensitive)
  final DateTime joinedAt;
  PlayerSubmission? submission;
}

class PlayerSubmission {
  final int buyInCount;               // >=1 unless markedAbsent
  final int remainingChips;           // >=0
  final DateTime submittedAt;
  final bool markedAbsent;            // true => buyInCount=0, remainingChips=0
}

class Transfer {
  final String from;
  final String to;
  final double amount;                // 2 decimal places
}

class Settlement {
  final List<Transfer> transfers;
  final String? adjustmentNote;
}

enum RoomStatus { open, settled }
enum CurrencySymbol { yuan, dollar, euro, pound }  // ¥ $ € £
```

**Identity:** `(room code, display name)` is the only identifier. No accounts. Case-insensitive name uniqueness within a room.

**Room code:** 4 random digits (`0000`–`9999`). For v2 there's only ever one active room per host phone, so collision regeneration is trivial.

## User Flows

### Host creates room

1. Host opens the app, lands on the home screen.
2. Tap **Create room**. Form: `startingAmount`, `chipsPerUnit`, `currencySymbol` (dropdown), optional chip-denomination list (Phase 2).
3. Submit → repository creates a `Room`, embedded server (re)starts bound to LAN IP and an ephemeral port, host navigates to the room screen.
4. Room screen shows: prominent 4-digit code, the LAN URL (e.g. `http://192.168.1.42:8080/r/4729`), and a QR code encoding that URL. Host shares with the table by holding up the phone.

### Player joins and submits

1. Player scans QR → phone browser opens `http://<host-ip>:<port>/r/<code>`.
2. If the host's server is unreachable (host backgrounded the app, on different WiFi, etc.), browser shows network error. Player rejoins WiFi or asks host to bring the app forward.
3. Page loads HTML served by the embedded server: form asks for **display name**.
4. Submit name → `POST /api/join` → server adds player.
5. Page swaps to submission form: **buy-in count** (numeric stepper, min 1) and **remaining chips** (numeric input, min 0). If `chipDenominations` is configured, a "Count by chip" tab opens a per-denomination calculator (Phase 2).
6. Submit → `POST /api/submit` → server records submission.
7. Page swaps to "Submitted. Waiting for host to settle." and polls `GET /r/<code>/status` every 5s. When `status` flips to `settled`, browser navigates to `/r/<code>/result`.

### Host settles

1. Host's room screen shows live roster: each player with status (`joined` / `submitted` / `absent`) and submitted numbers. Live-updated via Flutter state (no polling needed — host is in-process).
2. **Mark absent** button per player for joined-but-not-submitted players.
3. **Settle** button disabled until ≥2 players have non-absent submissions.
4. Tap Settle → repository runs `computeSettlement`:
   - Pass → `status = settled`, host navigates to result screen, players' next poll detects the flip.
   - Conservation off by `<5` chips → host sees confirm dialog: "Off by N chips. Override and proceed?" If confirmed, re-run with `override=true`.
   - Conservation off by `>=5` → error toast, no state change.

### Result view

1. Host's result screen (Flutter widgets) and players' result page (HTML at `/r/<code>/result`) both show the same content.
2. Per-player cards, sorted by net P&L descending. Each card:
   - Player name + net P&L (e.g., `+¥84.00`).
   - "Receives:" list (incoming transfers).
   - "Pays:" list (outgoing transfers).
   - "Even." if net is zero and no transfers.
3. Config summary at top.
4. "Settled with a N-chip recount adjustment" italic note if override was used.
5. **Copy as text** button — plaintext block suitable for pasting into WeChat/iMessage/Slack.
6. Read-only. If the host closes the app, the result is gone.

## Settlement Algorithm

Algorithmically identical to v1; ported from TypeScript to Dart.

### Step 1 — Conservation check

```
sum(remainingChips for non-absent players)
  == sum(buyInCount for non-absent players) * startingAmount
```

Pass → continue. `|delta| < 5` AND override flag → spread delta equally across non-absent players' `remainingChips` (`remaining -= delta / N`), continue, attach `adjustmentNote`. `|delta| >= 5` OR no override → error with `delta`.

### Step 2 — Per-player net P&L (money)

For each non-absent player:
```
chipsIn   = buyInCount * startingAmount
netChips  = adjustedRemaining - chipsIn
netMoney  = round2(netChips / chipsPerUnit)
```

Absorb total rounding residual into the player with the largest `|netMoney|` (alphabetical tiebreaker) so `sum(netMoney) == 0` exactly.

### Step 3 — Greedy minimize transfers

```
losers  = [(name, -net) for net<0], sort by amount desc, name asc
winners = [(name,  net) for net>0], sort by amount desc, name asc
while losers and winners:
  pay = min(losers[0].amt, winners[0].amt)
  emit Transfer(from=losers[0].name, to=winners[0].name, amount=pay)
  decrement both; pop the one that hit zero
```

At most `N-1` transfers. Deterministic.

### Step 4 — Edge cases

- All net zero → empty transfer list, "Everyone broke even."
- Two non-absent players → exactly one transfer.
- Fewer than two non-absent → settle disallowed (UI gate prevents reaching here).
- Penny rounding → handled by Step 2 residual absorption.

## Phase 2 Features

Out of scope for MVP; spec'd here so the data model stays forward-compatible.

### Chip-by-denomination calculator

Host can add a `chipDenominations` list during room creation: rows of `{label, value, color?}`. If present, the player submission UI gains a "Count by chip" tab. Players enter counts per denomination; client-side JS sums into `remainingChips`. No change to settlement logic or API.

### Future possibilities (explicitly punted)

- Persist room to local storage on app background, restore on next foreground.
- mDNS / Bonjour discovery so the QR isn't strictly necessary (players see "ColorUp room nearby" in a list).
- Tablet host mode with bigger UI.
- WeChat Mini Program port (would re-introduce a cloud dependency).
- Per-player share tokens (auth on top of the same room).

## Platform Requirements

### iOS

- **Min version:** iOS 15.
- **Info.plist:**
  - `NSLocalNetworkUsageDescription` — "ColorUp uses your local network to let other players' phones connect to this game session."
  - `NSBonjourServices` — only if we ship mDNS in v1 (not planned; add later).
- **Background:** no special background modes. App must stay foregrounded for the server to keep serving.

### Android

- **Min SDK:** API 24 (Android 7).
- **AndroidManifest.xml permissions:** `INTERNET`, `ACCESS_WIFI_STATE`, `ACCESS_NETWORK_STATE`.
- **Cleartext traffic:** required for `http://<lan-ip>:8080`. Enable via `android:usesCleartextTraffic="true"` on `<application>`. (HTTPS for a local server with a self-signed cert is more friction than it's worth for a casual game.)

## Validation Rules

- `startingAmount` ≥ 1, integer.
- `chipsPerUnit` ≥ 1, integer.
- `currencySymbol` from the fixed enum.
- `buyInCount` ≥ 1, integer (unless `markedAbsent`).
- `remainingChips` ≥ 0, integer.
- Display name: 1–24 chars after trim, unique per room (case-insensitive).
- Room code: matches `^\d{4}$`.

## Error Handling

- All API endpoints return `{ok: true, ...}` or `{ok: false, error: string}`. Player HTML pages surface errors inline near the relevant form field.
- Mutex acquisition is unbounded-wait (it's an in-process lock and contention is microseconds). No timeout error path needed unlike v1.
- Server bind failures (port already in use): try ephemeral ports until one succeeds.
- LAN IP discovery failure (e.g., not on WiFi): host UI shows "Connect to WiFi to start a room." Block room creation until LAN IP is available.

## Testing Strategy

- **Pure unit tests for settlement** (`test/settlement_test.dart`): same fixture cases as v1 ported to Dart — 2 players, 5 players, all even, rounding residuals, conservation failure, conservation override, deterministic tie order, absent players.
- **Repository integration tests** (`test/room_repository_test.dart`): in-memory state mutations under the mutex — create/join/submit/markAbsent/settle happy paths and rejection paths (duplicate name, missing player, settle-too-early).
- **HTTP handler tests** (`test/http_handlers_test.dart`): use `shelf`'s in-process testing helpers to hit each endpoint with crafted requests; assert response shape.
- **Manual end-to-end smoke test:** run on a physical iPhone, open the player URL from a second device on the same WiFi, walk through create → join (2 players) → submit → settle → result.
- **No widget tests for v1** — host UI is small enough that manual verification is faster than maintaining widget test boilerplate. Add Patrol / integration_test coverage if the UI surface grows.

## Distribution

- **v1 development:** sideload via Xcode (iOS) and `flutter run` (Android) for personal use and friend testing.
- **Wider distribution (Phase 3):** TestFlight (iOS, free, up to 100 testers) and Google Play internal testing (Android). App Store + Play Store full release requires the chip-denomination calculator and probably the persistence improvements first.

## Open Questions

None at design time. All branches resolved during brainstorming.
