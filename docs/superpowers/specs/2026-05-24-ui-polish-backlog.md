# ColorUp UI/UX Polish — Design Backlog

**Status:** Design in progress (brainstorming). This is the living backlog; we refine items one-by-one in the visual companion gallery, then group into implementation stages → spec(s) → plan(s).

**Visual reference (local, gitignored):** `.superpowers/brainstorm/<session>/content/` — key files: `system.html` (foundations), `screens-light.html` / `screens-dark.html`, `result-v5.html`, `currency.html`, `polish-gallery.html` (all four remaining categories).

---

## Locked decisions (foundation)

- **Direction:** "Clean Slate" — crisp, professional, near-white light + matching dark. **Ship both, follow OS.**
- **Mark:** edge-spot poker chip + custom **open-ring "C"** (tight gap). No arrow.
- **Color tokens (semantic, light / dark):**
  - bg `#FAFBFD` / `#0E1117`
  - surface `#FFFFFF` / `#161B26`
  - surfaceAlt `#F1F4F9` / `#1E2533`
  - border `#E6EAF0` / `#2A3242`
  - accent `#5B5BD6` / `#818CF8`
  - ink `#0F172A` / `#E8ECF4`
  - muted `#64748B` / `#94A3B8`
  - win `#079669` / `#34D399`
  - loss `#E11D48` / `#FB7185`
- **Type:** Space Grotesk (display/wordmark/titles), Inter (body/labels), monospace **tabular** for all money & codes.
- **Components:** primary button (accent), secondary/outline button, field, card, player row, app-bar icon buttons.

---

## Backlog (refine each in the gallery, then stage)

Legend: ☐ not started · ◐ design drafted (in gallery) · ✅ design locked

### Host screens (Flutter)
- ✅ **H1 · Home / Create** — identity hero (mark + wordmark + tagline), grouped create-room form, CTA. **Locked** (gallery: `home-detail.html`):
  - **Input model:** host enters *chips per buy-in* + *buy-in price* (money); app derives & displays the rate read-only. Storage keeps `chipsPerUnit = chips ÷ price`.
  - **Derived rate:** non-whole rates shown rounded ("≈ 33 chips = $1"), exact cents in math.
  - **App bar:** 🌐 language + currency-glyph buttons (top-right, no back arrow — root).
  - **Validation:** inline (option B) — red ring on bad field + message directly under it.
  - **Remember last config:** prefill chips / buy-in price / language toggle from previous room (lightweight prefs, not full history).
  - **Smart keypads + live currency prefix:** chips = integer pad, price = decimal pad; price field carries the active currency glyph as a prefix that follows the currency button.
  - **Tagline:** "Settle a poker session in seconds."
  - **Motion & haptics (per X7):** keypad/toggle → selection; language/currency sheet open → light, pick → selection; invalid field → shake + warning; Create room → medium impact + fade-through to connecting.
  - **Held (revisit during build):** hero-compress-on-keyboard (ship without).
- ◐ **H2 · Host** — code/QR hero (always visible), config demoted to a pill, "Your numbers" row, scannable roster, Settle CTA + helper.
- ◐ **H3 · Result** — ✓ "All settled" header, 🏆 winner banner, Pot(chips+$)/Players/Transfers stats, **Standings** (compact rows, tap → expand to B-style detail), **Settle up** consolidated list, footer **Share result** + **Done→Home**. Open: default expanded/collapsed on open.

### In-between states & dialogs (Flutter)
- ◐ **S1 · Empty roster** — "No one's joined yet — share the code" + Share CTA.
- ◐ **S2 · Creating/connecting loader** — branded ("Starting your room… finding your Wi-Fi address").
- ◐ **S3 · "Your numbers" input form** — name (locked after first) / buy-ins / remaining chips / Save.
- ◐ **S4 · Settle dialogs** — off-by-N override, not-enough-players, discard-room confirm.
- ◐ **S5 · Wi-Fi error + share-fail toast.**

### Player browser UI (assets/web)
- ◐ **P1 · Join** — enter name.
- ◐ **P2 · Submit** — buy-ins + remaining chips.
- ◐ **P3 · Waiting** — "Submitted, waiting…" + **provisional net** ("+$10 so far · final after settle").
- ◐ **P4 · Player result** — player-centric ("You finished +$16", who pays you/you pay) + peek at everyone.
- ◐ **P5 · Player errors** — name taken, room not found, room closed.
- Notes: theme follows the phone's light/dark; language = host's room locale; must match Clean Slate.

### Cross-cutting / branding
- ✅ **X1 · Language picker** — exists (system/en/zh), restyle to Clean Slate app-bar button.
- ◐ **X2 · Currency** — auto-detect from region (CN→¥, GB→£, euro-zone→€, else $), small app-bar button (shows current glyph), 4 options (¥ $ € £), **changeable mid-session like language**, persists. Requires: room currency becomes updatable + repo method + live refresh + player re-fetch.
- ◐ **X3 · Post-settle navigation** — Result → Done → Home; back-to-discard on Host. (Removed redundant "New room".)
- ◐ **X4 · Share image restyle** — `ResultShareCard` PNG → Clean Slate (decide fixed light vs dark vs follow-theme).
- ◐ **X5 · App icon** — chip mark → iOS app icon.
- ◐ **X6 · Launch screen** — branded splash (mark on Clean Slate bg), light + dark.
- ◐ **X7 · Motion & haptics (CORE)** — elevated from polish to a core, app-wide system (user: "that's the core experience"). **Full spec:** `docs/superpowers/specs/2026-05-24-motion-haptics-design.md`. Defined in gallery `motion-haptics.html`: principles (purposeful, fast/subtle 120–320ms, paired with haptics, honor Reduce Motion), a motion vocabulary (press scale .95, value pop, list stagger-in, skeleton shimmer, fade-through page transitions, error shake), a haptic vocabulary (selection / light / medium impact via Flutter `HapticFeedback`; success / warning via `gaimon`/`haptic_feedback` pkg — not in core API), and a per-screen map (Home, Connecting, Host, Result, Player web via `navigator.vibrate`, dialogs). Wrap in `AppMotion`/`AppHaptics` helpers. Its own implementation stage; applied to every screen.
- ☐ **X8 · Join-a-room entry** — let a user type a room code to connect (today: QR/link only; no manual fallback). Placement TBD (host-app "join as player" mode vs. a code field on the browser join page). **Deferred — refine in its own pass later.**

### Out of scope (later phases)
- History / "Recent sessions" (local persistence) — **Phase 2**, separate spec.
- "Tap when paid" payment tracking — out of scope (app informs, doesn't enforce).
- More than 4 currencies.

---

## Process

1. **Refine** each backlog item in the companion gallery (edit/add HTML), flip ◐ → ✅ as locked.
2. **Stage** the locked items into implementation stages (e.g., Stage 1 = token system + theme wiring; Stage 2 = host screens; Stage 3 = states/dialogs; Stage 4 = player UI; Stage 5 = currency mid-session; Stage 6 = icon/launch; Stage 7 = motion).
3. **Spec + plan** per stage → subagent-driven implementation.
