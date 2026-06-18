# Spec B — Host Enters For Multiple Players

**Status:** Design locked.
**Author:** William + Claude (brainstorming session 2026-06-03)
**Stage:** Second of the two specs agreed on 2026-05-31 (Spec A = room persistence + history, shipped). Builds on Spec A's persistence.

## Problem

From a real game: a player has to leave early and doesn't have time to count chips and key them in on their own phone, so a friend (or the host) does it for them. Today the host screen offers only a single **"Your numbers"** card — the host enters their *own* buy-ins + chips, the card collapses to a summary, and that's it. There is no way for the host to enter numbers for anyone who didn't join and submit from their own browser. Web-join is the only path to a roster row.

> User, testing the current build: "I can't add more players than myself."

## Goal

Let the host manually enter chip data for **any number of players** directly on the host device, with no upper limit — while web-join keeps working alongside.

Non-goals: changing the settlement math, changing the player web flow, multi-host, importing players from past rooms.

## The change in one line

The host screen's single-entry "Your numbers" card becomes an always-open **"Add player"** form. Each submit appends a player to the roster and clears the form for the next entry.

## Host screen layout

Order top → bottom (only the middle card changes shape):

1. **QR join hero** — unchanged. Web players can still scan and join into the same roster.
2. **Add player card** — replaces "Your numbers". Always visible (never collapses). Contains:
   - **Name** field (free text, 1–24 chars).
   - **Buy-ins** stepper (**min 0** — see "Zero buy-ins" below).
   - **Remaining chips** numeric field.
   - Live **Net** preview (computed from buy-ins × starting chips vs. remaining, ÷ chipsPerUnit) — kept per the design review.
   - **"Add to roster"** primary button.
3. **Roster** — now shows **every** player (the host's own entry included; the prior host-exclusion is removed). The row whose name matches the remembered host name shows a small **Host** badge.
4. **Settle bar** — unchanged; still gated on ≥2 active players.

Visual reference: `.superpowers/brainstorm/93630-1781683818/content/host-add-player.html`.

## Add flow

On **Add to roster**:

1. Validate name (non-empty, ≤24, not already taken) + chips (≥0) + buy-ins (≥0).
2. `RoomRepository.joinRoom(code, name)` then `RoomRepository.submitPlayer(code, name, buyInCount, remainingChips)` — both already exist and already persist through `RoomStore` (Spec A).
3. Row appears in the roster.
4. Form resets: name → empty, buy-ins → 1, chips → empty, Net → "—". The card stays open. (Reset buy-ins to 1, the common case — 0 is valid but rare.)
5. **No auto-focus** — the keyboard is not forced back into the name field after an add (per design decision: avoids a keyboard that never goes away during batch entry).

Name conflict (a roster entry with that name already exists, whether web-joined or host-added) → the existing `nameTaken` `RoomError`, surfaced as an inline error under the name field (same pattern the old "Your numbers" card used).

## Zero buy-ins

A player can legitimately have **0 buy-ins** — they never bought in, but walk away with chips another player *gifted* them at the table. Their net is `remaining / chipsPerUnit` (pure positive: they paid in nothing and leave with chips). This is conserved as long as the gifter's own remaining-chips reflect the loss — the existing off-by-N conservation check already enforces that, so no settlement-math change is needed.

Today `RoomRepository.submitPlayer` rejects this (`if (buyInCount < 1) throw buyInCountInvalid`). Changes:

- **Repo:** relax the guard to `if (buyInCount < 0)` — 0 becomes valid. This is the single source of truth (host form *and* web both submit through it).
- **Host Add-player stepper:** min becomes **0** (was 1).
- **Web stepper** (`assets/web/player.js`, `setBuy` clamps `Math.max(1, …)`): lower the floor to **0** as well, so a web player gifting/self-reporting is consistent with the host form. The existing `buyInCountInvalid` web error string stays (now only fires on negative, which the stepper can't produce).

Settlement already handles 0-buy-in players: marked-absent rows have always carried `buyInCount: 0`, so the solver and conservation code are proven against zero. The only difference here is a 0-buy-in row is **active** (counted in settlement), not excluded.

## Host name — badge + prefill

The host's display name is **remembered in preferences** (alongside the existing remembered chip config in `RoomDefaults`).

- **Prefill:** the Add-player form's name field pre-fills with the remembered host name **while no roster row matches it yet** — i.e., it offers the host's own name until the host has added themselves; once a roster entry with that name exists, the field prefills empty.
- **Badge:** the roster row whose name equals the remembered host name renders the **Host** badge. If no row matches (host hasn't added themselves, or removed their row), no badge shows.
- **Learning the name:** on a fresh install the remembered host name is empty, so the first add has no prefill. The first player the host adds is taken to be the host and their name is saved to prefs; from then on it's remembered and prefilled each game. If the host later accepts the prefilled name on a new room's first add, the stored name is unchanged; if they overwrite the prefill with a different name on that first add, the stored host name updates to the new value. (Bootstrapping assumption is "first-ever add = host"; thereafter it's name-matched. Acceptable for a cosmetic badge.)

## Row actions (⋯ menu)

Per roster row: **Edit numbers** + **Remove**. "Mark absent" is dropped from the UI.

- **Edit numbers** — unchanged: opens the edit sheet, re-reads a fresh snapshot, re-submits (admin override). Works for host-added and web-joined rows alike.
- **Remove** — new. Deletes the player's row from the room and persists. Backed by a new repo method:

```dart
Future<void> removePlayer({required String code, required String name}) async {
  return _mutex.protect(() async {
    final room = _rooms[code];
    if (room == null) throw RoomError(RoomErrorCode.roomNotFound, 'room not found');
    if (room.status != RoomStatus.open) throw RoomError(RoomErrorCode.roomClosed, 'room is closed');
    room.players.removeWhere((p) => p.name == name);
    await _store?.saveRoom(room);
  });
}
```

## Code: removed / kept

**Removed from the host screen:**
- The special host-as-player path: `_myName`, `_editingMyCard`, `_submitMyCard`'s collapse-to-summary behavior, the `_MySummary` widget, and `_mySubmission`.
- `rosterForDisplay`'s host-exclusion (`hostName` filter) — the roster now lists all players. Either drop the `hostName` parameter or always pass `null`; update `submissionProgress` similarly so the host's own entry counts like any other.
- The "Mark absent" UI action (from `PlayerRosterRow`'s ⋯ menu) and the `RoomRepository.markAbsent` method (now unused).

**Kept deliberately:**
- The `markedAbsent` field on `PlayerSubmission` and the `!markedAbsent` filters in `settlement.dart` / `result_view.dart` / `host_view.dart`. Rooms already settled and saved to disk (Spec A) may have `markedAbsent: true` serialized; the field must stay readable. It simply never gets set to `true` anymore. Removing it entirely would touch settlement math + JSON + the web status endpoint for no user benefit — out of scope.

**Repurposed:**
- `YourNumbersForm` → the Add-player form. It already takes name/buy-ins/chips/config + an `onSubmit(name, buyIns, chips)` callback and renders the live net. Changes: name is always editable (drop `nameLocked`), submit label becomes "Add to roster", and the parent clears/keeps it open instead of collapsing. Consider renaming the widget to `AddPlayerForm` for clarity since it's no longer host-specific.

## Data flow / persistence

No new persistence work. Spec A's `RoomRepository` → `RoomStore` write-through already fires on `joinRoom`, `submitPlayer`, and (new) `removePlayer`. An in-progress room with host-added players survives backgrounding/kill exactly like a web-joined room.

## Error handling

- **Name taken** → inline error under the name field; row not added; form keeps the entered values so the host can fix the name.
- **Remove a still-connected web player** → their next `/status` poll no longer finds them; the player web shows its existing "room not found / closed" state. Acceptable — the host is deliberately removing them.
- **Remove then re-add same name** → allowed; it's a fresh `joinRoom`.
- **Empty / invalid chips** → existing validation in the form (numeric ≥ 0).

## Testing

Unit:
- `removePlayer` — removes the named row + persists via store; no-op (no throw) on unknown name; throws `roomClosed` after settle.
- `submitPlayer` accepts `buyInCount: 0` (no longer throws `buyInCountInvalid`); still throws on negative.
- A 0-buy-in active player settles correctly: net = `remaining / chipsPerUnit`, included in the pot/transfers, conservation holds when a gifter's remaining offsets.
- Host-name pref round-trip (save/load); empty-default behavior.

Widget:
- Add-player form submit → a roster row appears and the form resets (name empty, buy-ins 1, chips empty) while staying visible.
- ⋯ menu shows **Edit numbers** + **Remove** (no "Mark absent").
- Remove action deletes the row.
- Host badge renders on the row whose name matches the remembered host name, and on no row when none matches.
- Two adds in a row produce two roster rows (no upper-limit regression).

## Spec self-review

- **Placeholders:** none — all behaviors specified.
- **Consistency:** roster-shows-all (host included) is consistent across layout, add-flow, and the removed host-exclusion. `markedAbsent` kept-but-unset is internally consistent (read path stays, write path gone).
- **Scope:** single spec, one plan. No settlement/web/persistence changes beyond the new `removePlayer` write-through.
- **Ambiguity:** host-name learning/bootstrap spelled out; name-conflict path spelled out; remove-web-player consequence spelled out.

## Out of scope / deferred

- Ripping out `markedAbsent` entirely (kept for on-disk back-compat).
- A "this is me" toggle (rejected in favor of remembered-name prefill).
- Bulk import of players from a previous room's roster (possible future convenience).
- Reordering roster rows manually.
