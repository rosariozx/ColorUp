# ColorUp UI/UX Polish — Design Backlog

**Status:** ✅ Design locked — all items (H1–H3, S1–S5, P1–P5, Motion & Haptics, X1–X7) locked in the visual companion gallery. Only **X8 (join-a-room)** is deferred to its own later pass. Ready to group into implementation stages → spec(s) → plan(s).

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
- **Type:** Plus Jakarta Sans (display/wordmark/titles), Inter (body/labels), **DM Mono** (tabular) for all money & codes. _(Chosen option C; superseded the initial Space Grotesk / Space Mono pick.)_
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
- ✅ **H2 · Host** — **Locked** (gallery: `h2-host-detail.html`, `host-decisions.html`):
  - **Layout:** permanent full-size code+QR hero with **Copy link + Share** (system sheet) and a pulsing **connection chip** (green→red on Wi-Fi drop); short **config pill** ("1,000 chips · $20 buy-in"); dedicated accent **"Your numbers"** card (host plays too); scannable **roster**; **Settle** CTA gated on ≥2 active + helper, pinned bottom.
  - **Improvements baked in:** (1) **chip reconciliation** line above Settle (amber "off by N + reason" → green ✓), pre-empts off-by-N dialog; (2) **submission progress** bar + "N of M in" with **waiting-first sort**; (3) **Copy link + Share**; (4) **connection chip**; (5) **live highlight/pulse** on new submissions.
  - **Decisions:** 1B host gets the dedicated card and is **excluded from the roster** (no duplicate); 2A **short** config pill (rate omitted); 3A QR **always full-size**; **4B host CAN edit any player's submission (admin override)** — surfaced via the row **⋯ menu → "Edit numbers"**; 5B that same **⋯ menu** also holds **"Mark absent"** (deliberate two-step avoids mis-taps; room for "Remove" later).
  - **Correction path (two ways, until settle):** (a) guests **edit their own submission on the web** (re-submit overwrites); (b) **host edits any player's numbers** as an admin override via the row ⋯ menu. Host edits own numbers via the "Your numbers" card. Last-write-wins (repo is mutex-guarded). Locked after settle. → drives Player UI P2/P3.
  - **Motion & haptics (per X7):** roster row slide-in + pulse + light impact on join/submit; reconciliation flips green + ✓ pop + success; Settle → medium impact + fade-through; Copy/Share/Refresh/⋯ → selection; Wi-Fi drop / off-by → warning.
- ✅ **H3 · Result** — **Locked** (gallery: `h3-result-detail.html`):
  - **Header:** ✓ "All settled" + room code + **timestamp** (kept) + config (chips · buy-in) in one quiet line; quiet italic **override note** if force-settled with missing chips.
  - **🏆 Winner banner** (accent gradient) → biggest winner name + amount.
  - **Stats:** Pot (chips + money, e.g. "7,000 · $140") · Players · Transfers ("min", from the exact solver).
  - **Standings:** compact ranked rows (rank · **initial-circle avatar** · name · net · signed net-bar); **tap → expands in place** to B-style detail (receives-from / pays-to). **Default: all collapsed.**
  - **Settle up:** consolidated flat transfer list ("Jake → William $16"). **Kept alongside** standings (per-person vs. actionable list — different questions).
  - **Footer:** **Share result** (primary) + **Done → Home** (no redundant "New room"). **Copy-as-text folded into Share's options** (Share opens an app action sheet: Share image / Copy as text) — no standalone button.
  - **Superlatives row:** under the winner banner — 💸 Rough night (biggest loss) · 🪙 Most buy-ins. (Biggest winner stays the banner.)
  - **"All square" state:** when nobody owes (everyone even / 2-player wash), a calm "All square — nothing to settle ✓" replaces the winner banner + settle-up list (gallery `h3-improvements.html`).
  - **Dropped:** tap-to-trace (#1) — redundant with the row-expand which already shows per-person pays/receives.
  - **Motion & haptics (per X7):** reveal = ✓ pops, winner fades in with a brief **confetti burst**, superlatives + stats + standings stagger-in, nets pop, one **success** haptic; row tap → expand (height+fade) + selection; Share → selection, saved → success; Done → fade-through Home.

### In-between states & dialogs (Flutter)
- ✅ **S1 · Empty roster** — **Locked** (gallery: `states-dialogs.html`): "No one's joined yet — share the code or QR" + Share invite CTA, in the roster slot under the QR hero. **Reassurance copy:** "Players appear here automatically — no need to refresh." First arrival → light impact + row slide-in.
- ✅ **S2 · Creating/connecting loader** — **Locked**: branded (spinning chip mark + skeleton shimmer), **stepped status** "Starting server → Finding Wi-Fi → Ready", subtitle "Finding your Wi-Fi address…". **Timeout fallback:** if the LAN IP doesn't resolve in a few seconds, stop and show the S5 Wi-Fi error with Retry — never an endless spinner.
- ✅ **S3 · "Your numbers" form** — **Locked** (gallery: `s3-your-numbers.html`):
  - **Fields:** Name (prefilled from last session — **host only**; editable first entry, **locked + 🔒** after join, inline-validated) · **Buy-ins stepper** (− / + , default 1, **capped 1–20**, tap-to-type beyond) · Remaining chips (integer keypad) with a **"Lost it all (0)"** quick-set · **Save/Update**.
  - **Live net** — "Net +$16.00" recomputed as you type (green up / red down); no gross line.
  - **Anti-troll guard** — soft amber warning when chips > total room chips (host); player web (P2) uses a generous fixed cap. Warns, never blocks. (Empty/invalid still blocks.)
  - **Shared form** — same layout for host entry, **admin-edit-guest** (H2-4B; guest name read-only, title "Edit Jake's numbers"), and player web **P2**.
  - **Future:** player-side remembered name = a future "profile" concept, explicitly **not** browser localStorage now.
  - **Motion & haptics (per X7):** stepper/keypad → selection; Save → medium impact; invalid → shake + warning.
- ✅ **S4 · Settle dialogs** — **Locked** (gallery: `states-dialogs.html`): **two** modals — off-by-N override ("Chips are off by N — settle anyway? result adjusted to balance", Cancel / Settle anyway) and discard-room confirm (destructive, Cancel / Discard). **Dropped the not-enough-players dialog** — redundant with the disabled Settle button + helper (≥2 gate). Destructive dialogs fire 📳 warning on open; slide-up + scrim fade.
- ✅ **S5 · Wi-Fi error + share-fail toast** — **Locked**: Wi-Fi-required full state ("No Wi-Fi connection — players join over local Wi-Fi; connect, then try again") + Retry. Share-fail snackbar now offers **Retry + Copy-as-text fallback** (a failed image share still gets the result out). 📳 warning. (No "Open Settings" deep link — declined.)

### Player browser UI (assets/web)
- ✅ **P1 · Join** — **Locked** (gallery: `p-series.html`): ColorUp mark + "Joining room 6586 · config", name field, Join. (No autofocus, per decision.)
- ✅ **P2 · Submit** — **Locked**: reuses the **S3 form** (buy-ins stepper, "lost it all", live net), anti-troll guard with a **generous fixed cap** (browser can't read room total). Doubles as the **edit** form (prefilled) from P3. Chips field uses `inputmode="numeric"` (number pad).
- ✅ **P3 · Waiting** — **Locked**: ✓ "You're in" + pulsing "Waiting for the host to settle…" + **provisional net** ("not final — confirmed after everyone settles") + **"Edit my numbers"** → reopens P2 prefilled, allowed **until the host settles**. **Waiting progress** "N of M players in". (Resolves the H2-4 correction path — guests self-correct; host can also admin-edit.)
- ✅ **P4 · Player result** — **Locked**: player-centric — big "You finished +$16", a You-pay / You-receive card, and a **peek at everyone** (read-only standings). **"Share my result"** via `navigator.share`. "All square" mirror when even.
- ✅ **P5 · Player errors** — **Locked**: name taken / room not found / room closed (Clean Slate error cards).
- ✅ **P-cross** — **Reconnecting…** state (host phone = server; failed poll → reconnect, falls to "room closed" only if truly gone). **Auto-reveal** P3→P4 on settle (+ vibrate). Theme follows phone OS; language = host's room locale; haptics via `navigator.vibrate()` where supported (iOS Safari degrades gracefully).

### Cross-cutting / branding
- ✅ **X1 · Language picker** — exists (system/en/zh), restyle to Clean Slate app-bar button.
- ✅ **X2 · Currency** — **Locked** (gallery: `currency.html`, `x-series.html`): auto-detect from region (CN→¥, GB→£, euro-zone→€, else $), small app-bar button showing the current glyph, 4 options (¥ $ € £), persists. **Glyph-only** — swaps the symbol, **no FX conversion** ($20 → ¥20; math stays in money units). **Changeable mid-session** on Home + Host + Result (like language) → every amount re-renders + player web re-fetches. Requires: room currency becomes updatable + repo method + live refresh + player re-fetch.
- ✅ **X3 · Post-settle navigation** — settled by the screen work: Result → **Done → Home**; Host back arrow → discard-confirm. No redundant "New room".
- ✅ **X4 · Share image restyle** — **Locked** (gallery `x-series.html`): a **full settlement image** — header (room/date/config) + Pot/Players/Transfers stats + **full standings** (net bars) + **"Who pays who"** payment list. Purpose = clean settlement info to act on in chat (not bragging). **Follows the host's theme** (light or dark to match the app at settle time).
- ✅ **X5 · App icon** — **Locked**: white background, accent chip (option B), chip sized to fill comfortably (not maxed). iOS masks corners; bg fills the square.
- ✅ **X6 · Launch screen** — **Locked**: static OS splash = mark on Clean Slate (light/dark follows OS). Boot intro = **chip flip/spin** (option B) settling into the wordmark (~700–900ms), then Home.
- ✅ **X7 · Motion & haptics (CORE)** — **Locked** (full spec committed). Elevated from polish to a core, app-wide system (user: "that's the core experience"). **Full spec:** `docs/superpowers/specs/2026-05-24-motion-haptics-design.md`. Defined in gallery `motion-haptics.html`: principles (purposeful, fast/subtle 120–320ms, paired with haptics, honor Reduce Motion), a motion vocabulary (press scale .95, value pop, list stagger-in, skeleton shimmer, fade-through page transitions, error shake), a haptic vocabulary (selection / light / medium impact via Flutter `HapticFeedback`; success / warning via `gaimon`/`haptic_feedback` pkg — not in core API), and a per-screen map (Home, Connecting, Host, Result, Player web via `navigator.vibrate`, dialogs). Wrap in `AppMotion`/`AppHaptics` helpers. Its own implementation stage; applied to every screen.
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
