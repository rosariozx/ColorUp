# ColorUp — Motion & Haptics System Design

**Status:** Design locked (foundation). Part of the UI/UX polish (backlog item **X7**, elevated from "polish" to a **core, app-wide system** per user: "that's the core experience").

**Visual reference (local, gitignored):** `.superpowers/brainstorm/<session>/content/motion-haptics.html` (live demos).

**Scope:** Every surface — host Flutter screens, dialogs/loaders, and the player browser UI. This is its own implementation stage, applied across screens rather than bolted onto one.

---

## Principles

1. **Purposeful** — motion confirms an action or guides the eye; it is never decoration. Every animation answers "what just happened?"
2. **Fast & subtle** — 120–320ms, gentle ease-out. Felt more than seen. Nothing bounces, overshoots hard, or lingers.
3. **Paired with haptics** — key moments hit eyes + fingers together (press, success, arrival, error). That pairing is the "premium" feel.
4. **Respectful** — honor OS **Reduce Motion** (`MediaQuery.disableAnimations`, iOS setting) → fall back to plain fades, keep haptics. Never block interaction waiting on an animation.

---

## Motion vocabulary

| Token | Spec | Used for |
|---|---|---|
| **Press** | scale → 0.95, ~80ms, ease-out | Any tappable: buttons, pills, icon buttons, rows |
| **Value pop** | scale 1.0 → 1.16 → 1.0 on reveal | Net totals, winner amount, reconciliation ✓ |
| **List stagger-in** | translateY 8px + fade, ~40ms apart | Roster rows arriving, Result standings |
| **Skeleton shimmer** | 1.4s shimmer sweep | Connecting / loading (S2), QR not yet resolved |
| **Page fade-through** | old fades out → new fades in, ~200ms | Route transitions (Home→Host→Result) |
| **Error shake** | ±4px horizontal, ~1 cycle | Invalid field on submit |
| **Sheet/dialog** | slide up + scrim fade | Language/currency sheets, settle dialogs |
| **Snackbar** | slide in from bottom | Share-failed, copied, errors |
| **Connection beacon** | pulsing ring on the status dot | Host "alive" indicator (visual only, no haptic) |

**Implementation:** Flutter built-in implicit animations (`AnimatedContainer`, `AnimatedOpacity`, `AnimatedSwitcher`, `Hero`) + `flutter_animate` for staggers; route transitions via GoRouter `CustomTransitionPage` (fade-through). Player web: equivalent CSS transitions/keyframes.

---

## Haptic vocabulary

| Feel | API | When |
|---|---|---|
| **Selection** | `HapticFeedback.selectionClick()` | Light taps: buttons, toggle, keypad, tab/sheet selection, Refresh, Edit, Absent |
| **Light impact** | `HapticFeedback.lightImpact()` | A guest joins/submits (roster update), QR resolves, item arrives |
| **Medium impact** | `HapticFeedback.mediumImpact()` | Committing: Create room, Settle, Submit my numbers |
| **Success** | `gaimon` / `haptic_feedback` pkg (success) | Chips balance ✓, settlement completes, share saved |
| **Warning** | `gaimon` / `haptic_feedback` pkg (warning) | Off-by-N override prompt, Wi-Fi drop, name-taken / validation error |

**Important:** Flutter's core `HapticFeedback` exposes only impact + selection + `vibrate()`. **Success/Warning notification patterns are NOT in the core API.** Options: add a small package (`gaimon` wraps iOS `UINotificationFeedbackGenerator`; `haptic_feedback` is cross-platform), or approximate (success = two quick light impacts). Decision deferred to the implementation stage; either is acceptable.

**Player web haptics:** `navigator.vibrate()` where supported (Android Chrome). iOS Safari ignores it — degrade gracefully (motion still plays; no error).

---

## Per-screen map

- **Home / Create** — keypad & toggle → selection; language/currency sheet open → light, pick → selection (app-bar glyph cross-fades); invalid field → shake + warning; **Create room** → medium + fade-through to connecting.
- **Connecting (S2)** — branded skeleton/loader shimmer; QR resolves → fades in + light.
- **Host** — guest joins/submits → row slides in + brief pulse + light, progress bar grows; chips reach balance → reconciliation flips green, ✓ pops + success; **Settle** → medium + fade-through; off-by / Wi-Fi drop → warning.
- **Result** — reveal: ✓ header pops, winner banner fades, standings stagger in; net totals pop on entry + success once; Share → selection, saved → success.
- **Player (web)** — same motion via CSS; haptics via `navigator.vibrate()` where supported; Submit → press + short vibrate; result reveal mirrors host.
- **Dialogs & toasts** — sheets/dialogs slide up + scrim fade; destructive (discard) → warning on open; snackbars slide in from bottom.

---

## Implementation approach

- Wrap everything in two tiny helpers — **`AppHaptics`** (one-line semantic calls: `AppHaptics.commit()`, `.select()`, `.arrive()`, `.success()`, `.warning()`) and **`AppMotion`** (shared durations/curves + reusable transition builders) — so call sites stay one line and Reduce-Motion / platform branching lives in one place.
- Add the success/warning haptic package (or the two-light-impacts fallback) behind `AppHaptics` so call sites don't care.
- Honor `MediaQuery.disableAnimations`: `AppMotion` returns zero-duration / fade-only variants; haptics still fire.
- **Its own implementation stage**, sequenced after the screens exist so each screen wires in its mapped motion/haptics.

---

## Open questions

1. **Success/Warning haptics** — add `gaimon`/`haptic_feedback` package, or approximate with stacked light impacts? (Either fine; decide at build.)
2. **Player-web haptics** — worth wiring `navigator.vibrate()` at all given iOS Safari (the likely majority) ignores it? (Lean: yes, it's nearly free and helps Android guests.)
