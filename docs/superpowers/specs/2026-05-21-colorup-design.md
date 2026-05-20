# ColorUp — Design Spec

**Date:** 2026-05-21
**Status:** Approved (awaiting implementation plan)

## Summary

ColorUp is a web app that settles a casual Texas Hold'em session: each player enters their buy-in count and remaining chips, and the app returns a minimized list of who pays whom in real money. Goal: minimize both the math effort and the number of money transfers a friend group has to do after a game night.

The name comes from the poker term *color up* — the end-of-session ritual where small chips are exchanged for larger ones before cashing out.

## Goals & Non-Goals

**Goals**
- Multi-device session: host creates a room, players join from their own phones, host hits "settle."
- Settle 10-12 players in seconds with a clean, copy-pasteable result.
- Zero install, zero account, zero ongoing cost beyond a free Vercel tier.

**Non-Goals**
- Real-money handling (Venmo/WeChat Pay integration). Output is a textual transfer list; humans send the actual money.
- Hand-by-hand tracking, blind structure, tournament management.
- Authentication / persistent user identity / cross-session history.
- Native iOS/Android app.

## Architecture

**Stack:** Next.js 15 (App Router) on Vercel, with Vercel KV (Upstash Redis) for room state. Single deployable unit. Server actions handle all mutations; no separate API service.

**Routes**
- `/` — landing; "Create Room" or "Join Room" (4-digit code entry).
- `/r/[code]/host` — host view: configure room, watch roster, hit Settle.
- `/r/[code]` — player view: type name, enter buy-in count + remaining chips, submit.
- `/r/[code]/result` — public settlement result page.

**Server actions:** `createRoom`, `joinRoom`, `submitPlayer`, `markAbsent`, `settleRoom`.

**Concurrency:** every mutating action acquires a Redis lock (`SET lock:<code> <token> NX PX 3000`) around the read-modify-write of the room blob, releases on completion. Prevents corruption from rare concurrent submits.

**Persistence:** rooms live in KV under `room:<code>` with 24-hour TTL refreshed on every write. No long-term storage, no history, no per-user records.

**Hosting URL:** `https://colorup.vercel.app` by default (Vercel auto-assigns). Custom domain optional, not required to ship.

## Data Model

```ts
type Room = {
  code: string;                    // "4729" — 4 random digits
  createdAt: number;               // unix ms
  status: "open" | "settled";
  config: {
    startingAmount: number;        // chips per buy-in, e.g. 1000
    chipsPerUnit: number;          // chips per 1 unit of money, e.g. 50
    currencySymbol: string;        // "¥" | "$" | "€" | "£"
    chipDenominations?: {          // optional, Phase 2
      label: string;
      value: number;
      color?: string;
    }[];
  };
  players: Player[];
  settlement?: {
    transfers: Transfer[];
    adjustmentNote?: string;       // e.g. "Settled with a 3-chip recount override"
  };
};

type Player = {
  name: string;                    // unique within room
  joinedAt: number;
  submission?: {
    buyInCount: number;            // integer >= 1
    remainingChips: number;        // integer >= 0
    submittedAt: number;
    markedAbsent?: boolean;        // host-set; implies buyInCount=0, remainingChips=0
  };
};

type Transfer = {
  from: string;                    // player name
  to: string;                      // player name
  amount: number;                  // money, in chosen currency, 2 decimal places
};
```

**Identity:** `(room code, display name)` is the only identifier. No accounts. Name collisions within a room are rejected at `joinRoom` with an inline error.

**Room code:** 4 random digits (`0000`–`9999`). On collision with an active room at `createRoom`, regenerate. Effective namespace is small but well within capacity for casual concurrent use; if abuse becomes a concern later, widen to 5 digits or add letters.

## User Flows

### Host creates room

1. Host lands on `/`, taps **Create Room**.
2. Form: `startingAmount`, `chipsPerUnit`, `currencySymbol` (dropdown), optional chip-denomination list (Phase 2).
3. Submit → `createRoom` server action generates a 4-digit code, writes the room blob with 24h TTL, redirects host to `/r/<code>/host`.
4. Host page shows the code prominently with a **Copy join link** button (`/r/<code>`) and a client-side-rendered QR code.

### Player joins and submits

1. Player opens link or types code → `/r/<code>`.
2. Invalid code → "Room not found or expired." Settled room → redirect to `/r/<code>/result` (read-only).
3. Open room: form asks for **display name**. `joinRoom` action adds empty `Player`. Name collision → inline error.
4. Submission form: **buy-in count** (numeric stepper, min 1) and **remaining chips** (numeric input, min 0). If `chipDenominations` is configured, a "Count by chip" tab on the remaining-chips field opens a per-denomination calculator (Phase 2).
5. Submit → `submitPlayer` action sets `submission` on that player.
6. After submitting, page shows "Submitted. Waiting for host to settle." and polls `/r/<code>` every 5s. When `status` flips to `settled`, auto-redirect to `/r/<code>/result`.

### Host settles

1. Host page shows the roster with each player's status (`joined` / `submitted`) and submitted numbers.
2. **Refresh** button (manual) re-fetches the room.
3. **Mark absent** button on any joined-but-not-submitted player's row sets `markedAbsent=true` with zeroed values.
4. **Settle** button disabled until ≥2 players have non-absent submissions. On click → `settleRoom` action acquires lock, runs validation + settlement, writes result.
   - Conservation check passes → status flips to `settled`, redirect to result page.
   - Conservation off by `<5` chips → host sees a confirm dialog: "Off by N chips — usually a recount error. Override and proceed?" If host confirms, the action re-runs with `override=true`, the delta is spread equally across `remainingChips` before settlement, and `adjustmentNote` records the override. If host cancels, status stays `open`.
   - Conservation off by `>=5` chips → action returns an error, status stays `open`, host sees "Off by N chips — please recount."

### Result view

1. `/r/<code>/result` is publicly readable. Anyone with the URL sees the same view.
2. Per-player cards, sorted by net P&L descending. Each card shows:
   - Player name and net P&L in money (e.g., `+¥84.00` / `-¥42.00` / `¥0.00`).
   - "You receive:" list of incoming transfers (if any).
   - "You pay:" list of outgoing transfers (if any).
   - "Even." if net is zero and no transfers.
3. Config summary (starting amount, ratio, currency) shown at top.
4. **Copy result as text** button — plaintext version of the page suitable for pasting into WeChat/iMessage/Slack.
5. If room was settled with a recount override, an italic "Settled with a N-chip recount adjustment" note appears below the config summary.
6. Read-only — no editing post-settle. Room is frozen until TTL expiry.

## Settlement Algorithm

### Step 1 — Conservation check

Before settling, verify:
```
sum(remainingChips for all non-absent players)
  == sum(buyInCount for all non-absent players) * startingAmount
```

If equal → proceed. If off by `<5` chips and host overrides → spread the delta equally across all non-absent players' `remainingChips` (`remainingChips -= delta / N`), then proceed. If off by `>=5` → error.

### Step 2 — Per-player net P&L (in money)

For each non-absent player:
```
chipsIn   = buyInCount * startingAmount
netChips  = remainingChips - chipsIn         // signed integer
netMoney  = netChips / chipsPerUnit          // signed, rounded to 2 decimal places
```

After per-player rounding, accumulated rounding residuals may sum to a nonzero amount (typically ±0.01 to ±0.05). Absorb the residual into the player with the largest absolute `netMoney` so the invariant `sum(netMoney) == 0` holds exactly. Document in code.

### Step 3 — Greedy minimize transfers

```
losers  = [(name, -netMoney) for p where netMoney < 0], sort desc by amount, then by name
winners = [(name,  netMoney) for p where netMoney > 0], sort desc by amount, then by name

transfers = []
while losers and winners:
  (L, owe)  = losers[0]
  (W, owed) = winners[0]
  pay = min(owe, owed)
  transfers.append({from: L, to: W, amount: pay})
  if owe  - pay == 0: losers.pop(0)  else losers[0]  = (L, owe  - pay)
  if owed - pay == 0: winners.pop(0) else winners[0] = (W, owed - pay)
```

Output: at most `N-1` transfers. Deterministic (sort by amount desc, name asc as tiebreaker). Reproducible across reloads.

### Step 4 — Edge cases

- **All net zero** → empty transfer list. Result page shows "Everyone broke even."
- **Two players** → exactly one transfer.
- **Single non-absent player** → cannot happen under conservation; defensive assertion.
- **Penny rounding** → handled in Step 2 via residual absorption.

## Phase 2 Features

These are **not** in the MVP. They are spec'd here so we keep the data model and UI compatible.

### Chip-by-denomination calculator

Host can optionally add a `chipDenominations` list during room creation: rows of `{label, value, color?}`. If present, the player-side submission UI gains a "Count by chip" tab on the remaining-chips field. Players enter counts per denomination; the app sums into the same `remainingChips` field. No change to settlement logic.

### Possible future additions (explicitly punted)

- Per-session history accessible by host.
- Editing a settled room (currently frozen until TTL).
- WeChat Mini Program port.
- Per-player share tokens (instead of public result URL).

## Validation Rules

- `startingAmount` ≥ 1, integer.
- `chipsPerUnit` ≥ 1, integer.
- `currencySymbol` from a fixed enum: `¥`, `$`, `€`, `£`.
- `buyInCount` ≥ 1, integer (unless `markedAbsent`).
- `remainingChips` ≥ 0, integer.
- `display name` 1–24 characters, trimmed, unique within room (case-insensitive comparison).
- Room code matches `^\d{4}$`.

## Error Handling

- Server actions return `{ ok: true, ... }` or `{ ok: false, error: string }`. Client surfaces errors inline.
- Lock acquisition timeout (>3s wait): return "Try again in a moment." Should never happen under realistic load but is the failure mode.
- KV unavailable: surface as a clean "Service temporarily unavailable" — no half-written state because every action is one read + one write under a lock.

## Testing Strategy

- Pure unit tests for the settlement algorithm (`computeSettlement(players, config) -> Result`). Many fixed cases including: 2 players, 5 players, all-even, rounding residuals, conservation failure, conservation override.
- Server action integration tests with an in-memory KV mock: createRoom → joinRoom → submitPlayer → settleRoom happy path; name collision; settle before any submission; absent player flow.
- One end-to-end Playwright test for the host create / player join / settle flow on a local Next.js dev server.

## Open Questions

None at design time. All branches resolved during brainstorming.
