# Spec A — Room Persistence + History UI

**Status:** Design locked.
**Author:** William + Claude (brainstorming session 2026-05-31)
**Stage:** Stage 7 of the ongoing UI polish track (precedes Spec B — host-entry-for-others).

## Problem

Today the entire `RoomRepository` lives in memory. If the host backgrounds the app long enough for iOS to evict it — or force-quits — every in-progress room, every player submission, every config detail is gone. From a real game on 2026-05-31: "a player leaves early, the host keys in their chips, the game continues for another hour or two, the host doesn't want the app held in the foreground that whole time, but fears losing the data if they switch apps."

There is also no record of past sessions once a room is settled. The result screen exists only as long as the navigation stack does.

## Goals

1. **Persist the in-progress room across app suspend/kill/relaunch.** Reopen → resume into the live Host screen exactly where the host left off.
2. **Keep a permanent history of every settled room.** Surface it as a list the host can revisit.
3. **Introduce a Hub-style Home screen** that consumes both: a Resume banner when a room is active + entry points for Create, Join (placeholder), and History.

Non-goals: cloud sync, multi-device, sharing history with players, surfacing history in the player web UI.

## Architecture

### Storage layer — `RoomStore` (new service)

One JSON file per room on disk, kept in the app's documents directory.

```
<docs>/rooms/
  active.json            ← pointer to the active room code (one line, may be absent)
  <roomCode>.json        ← serialized Room (config, players, settlement)
  <roomCode>.json
  ...
```

Per-room files (not one big blob) for three reasons:

- Atomic per-row writes — a corrupted write only loses one room, not the whole library.
- Deleting one row from History is `unlink(<code>.json)` — no rewrite-everything dance.
- Listing the history is `dir.list().sort()` — no parse cost until a row is tapped (the list rows render from a small front-matter that's read lazily, but in practice rooms are tiny enough — ~1–2 KB — to parse in full).

`RoomStore` API:

```dart
abstract class RoomStore {
  Future<Room?>      loadActiveRoom();
  Future<List<Room>> loadSettledRooms(); // sorted: most recent settled first
  Future<void>       saveRoom(Room room); // upsert
  Future<void>       markSettled(Room room); // saveRoom + clear active.json
  Future<void>       deleteRoom(String code);
}
```

Backed by `path_provider` + `dart:io` `File`s. JSON via existing `dart:convert`. No DB engine — sqflite is overkill at this scale.

### Mutator layer — `RoomRepository` (existing, lightly extended)

The repo is already the single mutator and is mutex-guarded. We:

- Inject `RoomStore` into the repo constructor.
- After every mutating method (`createRoom`, `joinRoom`, `submit`, `markAbsent`, `settle`, `discardRoom`, `updateRoomCurrency`), call `_store.saveRoom(_room)` while still inside the mutex.
- On `settle()` additionally call `_store.markSettled(_room)` so the active pointer is cleared in the same atomic-feeling step.
- On `discardRoom()` call `_store.deleteRoom(code)` and clear `active.json`.

Writes are small (~1–2 KB) and the mutex already serializes them, so we don't need a background queue. Crash safety: every state change is durable on disk before the in-memory mutex releases.

### App lifecycle on launch

1. `main()` builds providers as today.
2. The root widget runs `RoomStore.loadActiveRoom()` (async, splash screen visible).
3. If present:
   - Hydrate `RoomRepository` with the loaded room.
   - Start `EmbeddedServer` bound to the current LAN IP (which may differ from last session — see "WiFi change" below).
   - Navigate to `/` (the Hub) — the Resume banner picks up the active room.
4. If absent:
   - Skip server start (no live room to serve).
   - Navigate to `/`.

### WiFi / IP change behavior

The room data is intact; only the embedded server's bind address changes. When the host resumes:

- New IP, new QR shown by the Host screen (already true today).
- Old QRs that were scanned before the close are dead. Players who had the old URL open get a connection error from the `EmbeddedServer` (already handled by the player web's reconnecting screen).
- Recovery for stuck players: host either re-shares the new QR, or uses **Spec B** (manual multi-player entry) to key chips on their behalf.

No new UI is needed — this falls out of the current architecture.

## UI screens

### Hub screen (`/`) — NEW

**Replaces** the current Landing as the app's root.

Visual reference: `.superpowers/brainstorm/85521-1780217863/content/hub-v3-clean-slate.html` (later refined in `hub-v3a-polish-v3.html`).

Anatomy (top → bottom):

1. **AppBar** — transparent, only `actions`: existing `CurrencyPickerButton` + `LanguagePickerButton`. No back arrow (root).
2. **Hero** — centered: `ChipMark(size: 62)` + "ColorUp" wordmark (28px Plus Jakarta Sans 800, -0.5 letter-spacing) + tagline ("Settle a poker session in seconds.", muted, 13px).
3. **Resume banner** — _only_ when an active room exists. Background `accent-soft` (`#EEEEFB` light / `#232645` dark), border `accent-soft-border` (`#D6D8F2` / `#3D4172`), radius 14, padding 13×14. Left: 9px pulsing green dot (win color, 1.8s ease loop). Middle: "RESUME" label (10px, 1px letter-spacing, accent, uppercase, 700), "Room #1234" (15px Plus Jakarta 700), "5 players · ongoing" (11.5px muted). Right: 20px accent chevron. Tap → `context.go('/host/$code')`.
4. **Button stack** (full-width vertical, gap 12):
   - **Create room** — `PrimaryButton`-shape (accent fill, 58px, 17px Plus Jakarta 700, white text, soft accent shadow). Tap → confirm-discard dialog if active room exists, else navigates to `/create`.
   - **Join** — same shape, `surface-alt` fill, dashed `disabled-border`, `disabled-ink` text. No icon, no badge. `onPressed: null`.
   - **History** — same shape, `surface` fill, 1.5px `border`, ink text. Leading 20px stroke clock icon (the only retained icon in the menu — its identity). Tap → navigates to `/history`.

Empty state (no active room): Resume banner simply isn't rendered; the menu sits flush under the tagline.

Discard-confirm dialog (when tapping Create with active room): title "Start a new room?" — body "A room is already running. Discarding will end it for any connected players." — actions: `Cancel` (default) + `Discard & create` (destructive, red). Same destructive styling as the existing Host-screen back-arrow discard.

### History screen (`/history`) — NEW

Visual reference: `history-rows-v9.html` (left frame, square tile) + `history-rows-v8.html` (typography polish). See "Out of scope" for the session-name field that surfaces here later.

Anatomy:

1. **AppBar** — standard: back arrow + "History" title (17px Plus Jakarta 700) + Currency + Language corner icons.
2. **List** — `ListView.builder` over `RoomStore.loadSettledRooms()`, newest first. Each row is a `Dismissible` (`DismissDirection.endToStart`) wrapping the row body. Thin dividers between rows (`border` color, 1px, indented 84px to align past the calendar tile).
3. **Row anatomy** — flex row, padding 15×18, gap 14. Tap-pressed bg = `surfaceAlt` (`#F1F4F9` / `#1E2533`):
   - **Left** — calendar tile, **54×54 square**, content centered, `surfaceAlt` bg, 1px `border`, radius 12. Stacked: month abbrev (9.5px, 1.1 letter-spacing, muted, uppercase, 700) above day number (22px Plus Jakarta 800, -0.5 letter-spacing).
   - **Middle** — winner spotlight, third-person neutral throughout (no "you" emphasis):
     - Active room: "Alice **+$42**" — 15.5px Plus Jakarta 800 ink for the name, amount in DM Mono 700 win-color (`#079669` / `#34D399`) at 14.5px / -0.4 letter-spacing.
     - All-square room: "All square" — 15.5px Plus Jakarta 700 muted.
     - Meta line: "5 players · #1234" — 12px muted; code in DM Mono 10.5px `muted-soft`, inline (no chip background).
   - **Right** — pot pill: amount-only, 13.5px DM Mono 700 / -0.3 letter-spacing, `accent-soft` bg + `accent` ink, padding 7×13, fully rounded. Currency glyph follows the **room's stored currency** (not the host's current pref) — a room hosted in ¥ stays ¥ here even if the host has since switched to $. All-square rows use a neutral pill (`surfaceAlt` bg + 1px `border` + muted ink) — no winner story to celebrate.
4. **Swipe-to-delete** — row translates -92px on swipe-left, revealing a `loss`-colored backdrop (`#E11D48` / `#FB7185`) with a trash icon + "DELETE" label. Committing fires `RoomStore.deleteRoom(code)` and shows a dark snackbar pinned to the bottom: "Deleted · UNDO" (4s timer). Undo restores the in-memory list and re-saves the file.
5. **Empty state** — when `loadSettledRooms()` is empty: centered in the viewport: 72px soft `surfaceAlt` circle containing a 32px stroke clock icon (`muted` stroke), "No past sessions yet" headline (17px Plus Jakarta 700), "Settled rooms appear here. Tap one to revisit the results." sub-copy (13px muted).

### Create room screen (`/create`) — EXTRACTED

Today's Landing form, extracted into its own route as-is. Back arrow returns to Hub. No content changes — same `ChipMark` hero + create form card + `PrimaryButton`. Currency + Language picker actions remain in the AppBar.

### Result screen — TWO widgets sharing a body

To avoid mutating the locked-design `HostResultScreen` (post-settle path), History gets its **own** widget:

- **`HostResultScreen`** (existing, unchanged) — reached at `/host/:code/result` after the host taps Settle. Same chrome and footer it has today: "Settlement results" AppBar title + Currency picker + Language picker + footer with `Share result` + `Done`.
- **`HistoryResultScreen`** (NEW) — reached at `/result/:code` when tapping a row in History. Chrome diffs:
  - AppBar **leading**: native back arrow (returns to History via nav stack).
  - AppBar **title**: empty.
  - AppBar **actions**: `LanguagePickerButton` only. The `CurrencyPickerButton` is dropped — it triggers a live re-key of the room's currency, which doesn't make sense for a settled archive.
  - Footer: single `PrimaryButton` "Share result". No "Done" — the back arrow handles return.

Body extraction: the shared layout (centered ✓ header + winner banner + superlatives row + stats row + Standings card + Settle-up card + adjustment note) moves into a new `ResultBody` widget that both screens compose. No visual changes to any of those sections.

Meta line below "All settled" stays as today's single muted line ("Room #1234 · MM/DD HH:MM · 1,000 chips · $20 buy-in") — a richer visual treatment is parked in Deferred.

Route changes:

```
/host/:code/result    → HostResultScreen      (unchanged path)
/result/:code         → HistoryResultScreen   (new)
```

## Routing

```
/                       → HubScreen              (new)
/create                 → CreateRoomScreen       (extracted from old Landing)
/host/:code             → HostScreen             (unchanged)
/host/:code/result      → HostResultScreen       (unchanged)
/result/:code           → HistoryResultScreen    (new; tapped from History)
/history                → HistoryScreen          (new)
```

Two distinct Result routes/widgets that share a common `ResultBody`. `HostResultScreen` is preserved as-is to keep the locked post-settle design unchanged.

## Data model

Pure data classes already; gain `toJson()` / `fromJson()` factories:

- `Room` — `code`, `createdAt`, `status`, `config`, `players[]`, `settlement?`, `settledAt?`, `hostLocale?`.
- `RoomConfig` — `startingAmount`, `chipsPerUnit`, `currencySymbol`.
- `Player` — `name`, `joinedAt`, `submission?`, `absent`.
- `PlayerSubmission` — `buyInCount`, `remainingChips`, `submittedAt`.
- `Settlement` — `transfers[]`, `adjustmentChips?`.
- `Transfer` — `from`, `to`, `amount`.

JSON shape stays internal (versioned by a top-level `version: 1` field for future migration headroom). Enums (`RoomStatus`, `CurrencySymbol`) serialized as their `name` string.

A `settledAt: DateTime` field is added to `Room` and set inside `settle()` so the History list can sort by it (rather than `createdAt`, which is misleading for a room that started days before settling).

## Error handling

- **Corrupted room file** — caught at parse time inside `RoomStore.loadActiveRoom` / `loadSettledRooms`. Strategy: log + skip that file (don't crash the app). The user sees one fewer row in History, or the Resume banner doesn't appear; no data is lost from other rooms.
- **Schema version mismatch** — `version` field at the top of each file. On read, if version > supported, skip + log (forward-compat). On read, if version < supported, run migration (none yet — placeholder for future).
- **Disk full / write failure** — bubble up to caller. `RoomRepository` mutating methods are awaited from UI; show a snackbar on failure ("Couldn't save — try again"). In practice the docs directory has hundreds of MB available and each file is < 5 KB, so this is genuinely rare.
- **Active pointer references a missing room file** — clear the pointer, log, continue as if there were no active room.

## Testing

Unit tests:

- `RoomStore` — round-trip save/load for active + settled; deleteRoom; loadSettledRooms ordering by `settledAt`; markSettled clears active pointer.
- `Room.toJson` / `fromJson` round-trip for: fresh room, mid-game (some submitted, some absent), settled with adjustment, settled all-square.
- Version mismatch: forward-version file → silently skipped from `loadSettledRooms`, doesn't crash.
- Corrupt JSON file → skipped from list, no exception out of `RoomStore`.

Widget tests:

- `HubScreen` — renders hero + 3 buttons in expected order; tapping Create with no active room navigates `/create`; with active room, shows Resume banner pointing at the right code; tapping Create with active room opens discard-confirm dialog; tapping Resume navigates `/host/<code>`.
- `HistoryScreen` — empty state renders icon + copy; with N rooms, renders N rows in `settledAt` order; row tap navigates `/result/<code>`; swipe-to-delete + undo restores the row; final commit removes the row.
- Result screen "Done" visibility flag based on entry context.

Integration test: full host flow → settle → exit (simulated `RoomRepository` reset) → reload from store → Hub shows Resume banner; Host screen state matches pre-exit.

## Spec self-review

Placeholder scan: ✓ no TBDs in functional behavior. One implementation choice deferred ("route param vs. nav-stack inspection" for Result-from-History) — both are acceptable, plan-time decision.

Internal consistency: ✓ routing table matches screen descriptions; `RoomStore` API matches lifecycle and UI calls; data model fields align with rendering needs.

Scope check: ✓ single-spec sized. The persistence layer, Hub, History, route refactor, and Result-Done flag are tightly coupled around one user story. Spec B (manual multi-player entry) is separate as agreed.

Ambiguity check: ✓ row anatomy specified to the pixel + token; discard dialog copy + actions specified; empty-state and all-square copy specified; swipe behavior + snackbar timing specified.

## Out of scope (for this spec)

- Native "Join a room" flow — placeholder button only. Future spec.
- History grouping by month / section headers / weekday — explicitly rejected during brainstorming as visual clutter.
- Sharing history across devices.
- Search / filter in the History list (YAGNI for v1 — even a year of weekly games is ~50 rows).

### Deferred: Session name / label
Discussed during brainstorming and parked for a follow-up spec. The idea: add an optional free-text field to `Room` (working title: `name`) that the host fills in on Create ("Bob's place", "Friday cash", "Birthday game") and can edit post-settle from the Result screen. Surfaces as the leading element on line 2 of the History row (replacing `#code` when set), and inside the Hub Resume banner ("Resume **Friday cash**" instead of "Resume room #1234"). Falls back to today's display when empty. Visual reference: `history-rows-v9.html`. Why deferred: it's a real feature revamp (new model field + Create form change + Result edit affordance + Resume copy) — best handled as its own spec/PR after this persistence layer ships.

### Deferred: Result-screen meta-row redesign
The meta row under "All settled" ("Room #1234 · 05/30 14:32 · 1,000 chips · $20 buy-in") is currently a single muted text line. Tried three richer treatments — pill chips, 2×2 mini-grid card, spec strip — and none landed visually. Parked for a future visual pass. Visual references: `result-meta-row.html`. For now both `HostResultScreen` and `HistoryResultScreen` keep the existing single-line meta.
