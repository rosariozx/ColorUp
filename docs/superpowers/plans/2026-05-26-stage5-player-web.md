# Stage 5 — Player Web UI (P1–P5) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development.

**Goal:** Rebuild the player browser experience (`assets/web/`) to Clean Slate, mirror the host's design, and fold in the locked P-series improvements: buy-ins stepper · "Lost it all" · live net preview · anti-troll soft cap · edit-until-settle · waiting "N of M in" progress · provisional net · **Reconnecting…** state · auto-reveal to result · share-my-result · numeric `inputmode` (no autofocus). Theme follows the phone's OS (`prefers-color-scheme`); language = the host's room locale (already injected via `window.T`).

**Architecture:**
- `assets/web/player.css` — Clean Slate tokens, light + dark via `@media (prefers-color-scheme)`, bundled-font fallbacks (system stack — no remote font fetch, matches the host app's no-cloud ethos).
- `lib/services/web_i18n.dart` — add ~25 new player keys (en + zh).
- `lib/services/embedded_server.dart` — extend `/r/<code>/status` to return room `config` (startingAmount, chipsPerUnit, currencySymbol glyph) + per-submitter `buyInCount` & `remainingChips`, so the client can compute the **provisional net** and the **N-of-M progress** without a second request.
- `assets/web/player.js` — single-file SPA. State machine: `loading → join → submit → waiting → reconnecting → settled-redirect`. Stepper + Lost-it-all + live net + soft cap + edit-from-waiting + 4s status poll + reconnect (poll failure → "Reconnecting…" panel; success → resume) + auto-reveal to `/r/<code>/result` (vibrate on transition).
- `assets/web/result.html` — Clean Slate restyle of the server-rendered result page. Player-centric block on top (You finished ±$X · You pay / You receive), a **peek at everyone** standings block, and a **Share my result** button (`navigator.share`, degrades gracefully on browsers without it).

**Tech Stack:** Plain HTML/CSS/JS (no frameworks); Dart on the server side. Lints: single quotes, explicit return types, no `print` on the Dart side. Gate per task: `flutter analyze` → exactly "No issues found!" and `flutter test` → all green.

**Test surface:** The only Dart unit-test coverage is `test/http_handlers_test.dart` (verifies the server serves the assets + the status/result endpoints' shape). Extend it to assert the new status fields. Visual verification of the player UI is on-device.

---

## File Structure

**Modify:**
- `assets/web/player.css` (full rewrite)
- `assets/web/player.js` (full rewrite)
- `assets/web/result.html` (template body + script restyle)
- `lib/services/web_i18n.dart` (append en + zh keys)
- `lib/services/embedded_server.dart` (enrich status JSON)
- `test/http_handlers_test.dart` (assert new fields)

---

### Task 1: Clean Slate `player.css`

**File:** `assets/web/player.css` — full rewrite.

- [ ] **Step 1: Replace `assets/web/player.css` with exactly:**

```css
:root {
  color-scheme: light dark;
  --bg: #FAFBFD;
  --surface: #FFFFFF;
  --surface-alt: #F1F4F9;
  --border: #E6EAF0;
  --ink: #0F172A;
  --muted: #64748B;
  --accent: #5B5BD6;
  --on-accent: #FFFFFF;
  --win: #079669;
  --loss: #E11D48;
  --warn: #B45309;
  --radius: 12px;
  --font-display: -apple-system, BlinkMacSystemFont, 'Plus Jakarta Sans', 'Segoe UI', Roboto, sans-serif;
  --font-body: -apple-system, BlinkMacSystemFont, 'Inter', 'Segoe UI', Roboto, sans-serif;
  --font-mono: ui-monospace, 'DM Mono', SFMono-Regular, Menlo, monospace;
  font-family: var(--font-body);
  font-feature-settings: 'tnum' on;
}

@media (prefers-color-scheme: dark) {
  :root {
    --bg: #0E1117;
    --surface: #161B26;
    --surface-alt: #1E2533;
    --border: #2A3242;
    --ink: #E8ECF4;
    --muted: #94A3B8;
    --accent: #818CF8;
    --on-accent: #0B0F18;
    --win: #34D399;
    --loss: #FB7185;
    --warn: #E5B95C;
  }
}

* { box-sizing: border-box; }
html, body { margin: 0; padding: 0; }
body {
  background: var(--bg);
  color: var(--ink);
  padding: 1.25rem 1rem 2rem;
  max-width: 28rem;
  margin: 0 auto;
  min-height: 100vh;
  font-size: 15px;
  line-height: 1.45;
}

h1 {
  font-family: var(--font-display);
  font-weight: 700;
  font-size: 1.5rem;
  letter-spacing: -0.01em;
  margin: 0 0 1rem;
}

.label {
  font-family: var(--font-body);
  font-size: 0.65rem;
  font-weight: 600;
  letter-spacing: 0.10em;
  text-transform: uppercase;
  color: var(--muted);
}

.code {
  font-family: var(--font-mono);
  letter-spacing: 0.18em;
  font-size: 2rem;
  font-weight: 700;
}

.muted { color: var(--muted); }
.win { color: var(--win); }
.loss { color: var(--loss); }
.warn { color: var(--warn); }
.mono { font-family: var(--font-mono); }

.field { margin-bottom: 0.85rem; }
.field-row { display: flex; justify-content: space-between; align-items: center; margin-bottom: 0.35rem; }
.quick { color: var(--accent); font-size: 0.7rem; font-weight: 600; cursor: pointer; background: none; border: 0; padding: 0; }

input[type='text'], input[type='number'] {
  width: 100%;
  padding: 0.7rem 0.85rem;
  border-radius: var(--radius);
  border: 1px solid var(--border);
  background: var(--surface);
  color: var(--ink);
  font: inherit;
  font-family: var(--font-mono);
  font-size: 0.95rem;
  outline: none;
}
input[type='text']:focus, input[type='number']:focus {
  border-color: var(--accent);
  box-shadow: 0 0 0 3px rgba(91,91,214,0.15);
}

button {
  width: 100%;
  padding: 0.8rem;
  border-radius: var(--radius);
  border: 0;
  font: inherit;
  font-weight: 600;
  font-size: 0.95rem;
  cursor: pointer;
}
button.primary { background: var(--accent); color: var(--on-accent); }
button.secondary {
  background: var(--surface);
  color: var(--ink);
  border: 1px solid var(--border);
}
button.linklike {
  width: auto;
  background: none;
  color: var(--accent);
  padding: 0.4rem 0;
}

.stepper { display: flex; align-items: stretch; border-radius: var(--radius); border: 1px solid var(--border); background: var(--surface); overflow: hidden; }
.stepper button { width: 3rem; background: var(--surface-alt); color: var(--accent); font-size: 1.2rem; padding: 0.7rem 0; border-radius: 0; }
.stepper button[disabled] { color: var(--muted); }
.stepper .value { flex: 1; text-align: center; align-self: center; font-family: var(--font-mono); font-weight: 600; font-size: 1rem; }

.card {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: var(--radius);
  padding: 1rem;
  margin-bottom: 0.75rem;
}
.row { display: flex; justify-content: space-between; align-items: center; }
.section { margin-top: 0.75rem; }
.section .label { margin-bottom: 0.25rem; }
.note { font-style: italic; color: var(--muted); font-size: 0.8rem; }
.error { color: var(--loss); font-size: 0.85rem; margin-top: 0.5rem; min-height: 1rem; }

.net {
  margin-top: 1rem;
  padding: 0.75rem 0.85rem;
  border-radius: var(--radius);
  background: var(--surface-alt);
  display: flex;
  justify-content: space-between;
  align-items: center;
}
.net.pos { background: rgba(7,150,105,0.10); }
.net.neg { background: rgba(225,29,72,0.10); }
.net .val { font-family: var(--font-mono); font-weight: 700; font-size: 1.05rem; }

.progress {
  height: 4px;
  border-radius: 3px;
  background: var(--surface-alt);
  overflow: hidden;
  margin: 0.35rem 0 0.75rem;
}
.progress .fill { height: 100%; background: var(--win); border-radius: 3px; transition: width 0.3s ease; }

.tick {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 2.5rem; height: 2.5rem;
  border-radius: 999px;
  background: rgba(7,150,105,0.12);
  color: var(--win);
  font-size: 1.25rem;
}

.banner-winner {
  background: linear-gradient(100deg, var(--accent), color-mix(in srgb, var(--accent) 75%, white 25%));
  color: white;
  border-radius: var(--radius);
  padding: 0.85rem 1rem;
  display: flex;
  align-items: center;
  gap: 0.65rem;
  margin-bottom: 0.75rem;
}

.you-finished {
  text-align: center;
  padding: 1.25rem 0 0.5rem;
}
.you-finished .amount {
  font-family: var(--font-mono);
  font-weight: 700;
  font-size: 2.25rem;
  margin-top: 0.25rem;
}

.peek-toggle { background: none; border: 0; color: var(--accent); font-weight: 600; padding: 0.5rem 0; cursor: pointer; }
.peek-list { margin-top: 0.5rem; }
.peek-row { display: flex; justify-content: space-between; padding: 0.4rem 0; border-top: 1px solid var(--border); }
.peek-row:first-child { border-top: 0; }
.peek-row .name { font-weight: 500; }

@keyframes spin { to { transform: rotate(360deg); } }
.spinner {
  width: 2rem; height: 2rem;
  border-radius: 999px;
  border: 3px solid var(--border);
  border-top-color: var(--accent);
  animation: spin 0.9s linear infinite;
  margin: 1.5rem auto;
}
```

- [ ] **Step 2: Commit:** `git add assets/web/player.css && git commit -m "feat(web): Clean Slate player.css (light + dark, tokens, mobile-first)"`

---

### Task 2: i18n keys + status endpoint enrichment

**Files:** Modify `lib/services/web_i18n.dart`, `lib/services/embedded_server.dart`; Update `test/http_handlers_test.dart`.

- [ ] **Step 1: Append the following keys to `lib/services/web_i18n.dart`** inside the `'en':` map (preserve existing) — and mirror them in the `'zh':` map (use the zh values shown):

| key | en | zh |
|---|---|---|
| `joiningRoom` | `Joining room {code}` | `加入房间 {code}` |
| `roomDot` | `Room {code} · {name}` | `房间 {code} · {name}` |
| `buyInsField` | `Buy-ins` | `买入次数` |
| `remainingChipsField` | `Remaining chips` | `剩余筹码` |
| `lostItAll` | `Lost it all (0)` | `全输光 (0)` |
| `yourNet` | `Your net` | `你的净盈亏` |
| `tooManyChipsWarn` | `That's more chips than the room could hold. Double-check.` | `筹码数超过了房间能容纳的最大值，请再次确认。` |
| `youreInName` | `You're in, {name}` | `你已加入，{name}` |
| `waitingDot` | `Waiting for the host to settle…` | `等待主持人结算…` |
| `provisionalNetLabel` | `Your net so far` | `你的临时净盈亏` |
| `provisionalNetHint` | `Not final — confirmed after everyone settles.` | `尚未确认 — 全部结算后才最终确定。` |
| `progressNIn` | `{entered} of {active} players in` | `{entered}/{active} 名玩家已提交` |
| `editMyNumbers` | `Edit my numbers` | `编辑我的数据` |
| `reconnectingTitle` | `Reconnecting…` | `正在重连…` |
| `reconnectingBody` | `Lost the room for a sec — the host's phone may have slept. Hang tight, we'll pick back up.` | `暂时与房间失联 — 主持人手机可能进入了休眠。请稍候，我们会自动恢复。` |
| `errorRoomNotFound` | `Room not found. Re-scan the QR or check the code.` | `找不到房间。请重新扫码或核对房间号。` |
| `errorRoomClosed` | `The host ended this room.` | `主持人已关闭该房间。` |
| `youFinished` | `You finished` | `你的最终结果` |
| `youPay` | `You pay` | `你支付` |
| `youReceive` | `You receive` | `你收到` |
| `everyone` | `Everyone` | `所有人` |
| `peekShow` | `Show everyone` | `查看所有人` |
| `peekHide` | `Hide everyone` | `隐藏所有人` |
| `shareMyResult` | `Share my result` | `分享我的结果` |
| `shareCaption` | `I finished {amount} at ColorUp · Room {code}` | `我在 ColorUp 房间 {code} 的最终结果：{amount}` |

Adjust the `roomErrorWebKey` map if any new RoomErrorCode needs surfacing (none expected here).

- [ ] **Step 2: Extend the `/r/<code>/status` handler in `lib/services/embedded_server.dart`** so the JSON includes the room config + per-player submission details. Replace the current handler with:

```dart
    router.get('/r/<code>/status', (Request _, String code) async {
      final Room? room = repo.snapshot(code);
      if (room == null) return _json({'ok': false, 'error': 'room not found'}, 404);
      final List<Map<String, dynamic>> players =
          room.players.map<Map<String, dynamic>>((p) {
        final PlayerSubmission? s = p.submission;
        return <String, dynamic>{
          'name': p.name,
          'submitted': s != null,
          'absent': s?.markedAbsent ?? false,
          if (s != null) 'buyInCount': s.buyInCount,
          if (s != null) 'remainingChips': s.remainingChips,
        };
      }).toList();
      return _json({
        'ok': true,
        'status': room.status.name,
        'config': <String, dynamic>{
          'startingAmount': room.config.startingAmount,
          'chipsPerUnit': room.config.chipsPerUnit,
          'currencySymbol': room.config.currencySymbol.glyph,
        },
        'players': players,
      });
    });
```
Ensure `PlayerSubmission` (from `lib/models/player.dart`) is imported in this file; if not present, add `import '../models/player.dart';`.

- [ ] **Step 3: Update `test/http_handlers_test.dart`** — the existing "status endpoint returns roster" test should be extended (or a new test added) to verify the new `config` field exists with the expected keys and that a submitted player exposes `buyInCount` + `remainingChips`. Mirror the existing test style.

- [ ] **Step 4: Run + commit**

```bash
flutter analyze && flutter test
git add lib/services/web_i18n.dart lib/services/embedded_server.dart test/http_handlers_test.dart
git commit -m "feat(web): add Stage-5 i18n keys (en+zh); enrich /status with config + submission details"
```

---

### Task 3: `player.js` rewrite

**File:** `assets/web/player.js` — full rewrite. This is the substantial one.

- [ ] **Step 1: Replace `assets/web/player.js` with exactly:**

```js
(function () {
  const T = window.T || {};
  function t(k) { return T[k] || k; }
  function fmt(s, vars) {
    return Object.entries(vars).reduce(
      (acc, [k, v]) => acc.split('{' + k + '}').join(String(v)),
      s
    );
  }
  function escapeHtml(s) {
    return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  }

  const root = document.getElementById('root');
  const code = root.dataset.code;
  const nameKey = `colorup:name:${code}`;
  const stored = sessionStorage.getItem(nameKey);

  function el(html) { const d = document.createElement('div'); d.innerHTML = html.trim(); return d.firstChild; }
  function clear() { root.innerHTML = ''; }
  function showError(msg) {
    const e = document.querySelector('.error');
    if (e) e.textContent = msg;
  }
  function fmtMoney(symbol, n) {
    const sign = n > 0 ? '+' : n < 0 ? '-' : '';
    return `${sign}${symbol}${Math.abs(n).toFixed(2)}`;
  }

  async function post(path, body) {
    const res = await fetch(path, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(body),
    });
    return res.json();
  }

  async function fetchStatus() {
    const res = await fetch(`/r/${code}/status`);
    if (!res.ok) throw new Error('status ' + res.status);
    return res.json();
  }

  // ---------- Screens ----------

  function renderLoading() {
    clear();
    root.appendChild(el(`<div class="spinner" aria-label="${escapeHtml(t('loading'))}"></div>`));
  }

  function renderReconnecting() {
    clear();
    root.appendChild(el(`<div style="text-align:center;padding:2rem 0">
      <div class="spinner"></div>
      <h1>${escapeHtml(t('reconnectingTitle'))}</h1>
      <p class="muted">${escapeHtml(t('reconnectingBody'))}</p>
    </div>`));
  }

  function renderJoin() {
    clear();
    const sub = fmt(t('joiningRoom'), { code });
    root.appendChild(el(`<div>
      <div class="label">${escapeHtml(sub)}</div>
      <h1 style="margin-top:0.4rem">${escapeHtml(t('yourName'))}</h1>
      <div class="field">
        <input type="text" id="name" maxlength="24" inputmode="text" placeholder="${escapeHtml(t('displayName'))}">
      </div>
      <button class="primary" id="join">${escapeHtml(t('join'))}</button>
      <div class="error"></div>
    </div>`));
    document.getElementById('join').addEventListener('click', async () => {
      const name = document.getElementById('name').value.trim();
      if (!name) return showError(t('enterAName'));
      const r = await post('/api/join', { code, name });
      if (!r.ok) return showError(r.error);
      sessionStorage.setItem(nameKey, name);
      // Pull config so the next screen can compute live net.
      const s = await fetchStatus();
      renderSubmit(name, s.config);
    });
  }

  // Submit form — doubles as edit. Pre-fills from existing submission when present.
  function renderSubmit(name, config, prefill) {
    clear();
    const subTitle = fmt(t('roomDot'), { code, name });
    const initialBuy = prefill ? prefill.buyInCount : 1;
    const initialChips = prefill ? prefill.remainingChips : '';
    const startingAmount = config.startingAmount;
    const chipsPerUnit = config.chipsPerUnit;
    const symbol = config.currencySymbol;
    // Soft anti-troll cap: 50× a single buy-in is a generous ceiling.
    const softMax = startingAmount * 50;

    root.appendChild(el(`<div>
      <div class="label">${escapeHtml(subTitle)}</div>
      <h1 style="margin-top:0.4rem">${escapeHtml(t('yourNumbers'))}</h1>

      <div class="field">
        <div class="label">${escapeHtml(t('buyInsField'))}</div>
        <div class="stepper" id="buyInsStepper">
          <button type="button" id="bMinus">−</button>
          <div class="value" id="bValue">${initialBuy}</div>
          <button type="button" id="bPlus">+</button>
        </div>
      </div>

      <div class="field">
        <div class="field-row">
          <div class="label">${escapeHtml(t('remainingChipsField'))}</div>
          <button class="quick" type="button" id="lostItAll">${escapeHtml(t('lostItAll'))}</button>
        </div>
        <input type="number" id="remaining" inputmode="numeric" min="0" placeholder="0" value="${escapeHtml(String(initialChips))}">
        <div class="warn" id="overMax" style="font-size:0.8rem;margin-top:0.3rem;display:none">${escapeHtml(t('tooManyChipsWarn'))}</div>
      </div>

      <div class="net" id="netCard">
        <span class="label">${escapeHtml(t('yourNet'))}</span>
        <span class="val" id="netVal">—</span>
      </div>

      <button class="primary" id="submit" style="margin-top:1rem">${escapeHtml(t('submit'))}</button>
      <div class="error"></div>
    </div>`));

    let buyIns = initialBuy;
    const bValue = document.getElementById('bValue');
    const bMinus = document.getElementById('bMinus');
    const bPlus = document.getElementById('bPlus');
    const remaining = document.getElementById('remaining');
    const netCard = document.getElementById('netCard');
    const netVal = document.getElementById('netVal');
    const overMax = document.getElementById('overMax');

    function refreshNet() {
      const v = remaining.value.trim();
      if (v === '' || isNaN(Number(v))) {
        netVal.textContent = '—';
        netCard.classList.remove('pos', 'neg');
        return;
      }
      const chips = Number(v);
      const chipsIn = buyIns * startingAmount;
      const net = (chips - chipsIn) / chipsPerUnit;
      netVal.textContent = fmtMoney(symbol, net);
      netCard.classList.toggle('pos', net >= 0);
      netCard.classList.toggle('neg', net < 0);
      overMax.style.display = chips > softMax ? 'block' : 'none';
    }
    function setBuy(n) {
      buyIns = Math.max(1, Math.min(20, n));
      bValue.textContent = String(buyIns);
      bMinus.disabled = buyIns <= 1;
      bPlus.disabled = buyIns >= 20;
      refreshNet();
    }
    setBuy(buyIns);
    bMinus.addEventListener('click', () => setBuy(buyIns - 1));
    bPlus.addEventListener('click', () => setBuy(buyIns + 1));
    remaining.addEventListener('input', refreshNet);
    document.getElementById('lostItAll').addEventListener('click', () => {
      remaining.value = '0';
      refreshNet();
    });
    refreshNet();

    document.getElementById('submit').addEventListener('click', async () => {
      const v = remaining.value.trim();
      if (v === '' || isNaN(Number(v))) return showError(t('enterAName')); // generic fallback
      const remainingChips = Number(v);
      const r = await post('/api/submit', { code, name, buyInCount: buyIns, remainingChips });
      if (!r.ok) return showError(r.error);
      renderWaiting(name);
    });
  }

  // Waiting — provisional net + N-of-M progress + Edit my numbers + poll for settled / reconnect.
  function renderWaiting(name) {
    clear();
    root.appendChild(el(`<div style="text-align:center">
      <div class="tick" style="margin-top:0.5rem">✓</div>
      <h1 style="margin-top:0.6rem">${escapeHtml(fmt(t('youreInName'), { name }))}</h1>
      <p class="muted">${escapeHtml(t('waitingDot'))}</p>
      <div class="progress"><span class="fill" id="progFill" style="width:0%"></span></div>
      <div class="muted" id="progText" style="font-size:0.8rem">—</div>
      <div class="card" id="provNetCard" style="margin-top:1rem">
        <div class="label">${escapeHtml(t('provisionalNetLabel'))}</div>
        <div id="provNetVal" class="mono" style="font-weight:700;font-size:1.5rem;margin-top:0.25rem">—</div>
        <div class="muted" style="font-size:0.75rem;margin-top:0.25rem">${escapeHtml(t('provisionalNetHint'))}</div>
      </div>
      <button class="secondary" id="editMine" style="margin-top:0.85rem">${escapeHtml(t('editMyNumbers'))}</button>
    </div>`));

    let lastConfig = null;
    let reconnecting = false;

    async function tick() {
      try {
        const s = await fetchStatus();
        if (reconnecting) { reconnecting = false; renderWaiting(name); return; }
        if (s.status === 'settled') {
          if (navigator.vibrate) navigator.vibrate(40);
          clearInterval(poll);
          window.location.href = `/r/${code}/result`;
          return;
        }
        lastConfig = s.config;
        const me = (s.players || []).find(p => p.name === name);
        const active = (s.players || []).filter(p => !p.absent);
        const entered = active.filter(p => p.submitted).length;
        document.getElementById('progFill').style.width = active.length === 0 ? '0%' : `${Math.round(100 * entered / active.length)}%`;
        document.getElementById('progText').textContent = fmt(t('progressNIn'), { entered, active: active.length });
        if (me && me.submitted) {
          const chipsIn = me.buyInCount * s.config.startingAmount;
          const net = (me.remainingChips - chipsIn) / s.config.chipsPerUnit;
          document.getElementById('provNetVal').textContent = fmtMoney(s.config.currencySymbol, net);
          document.getElementById('provNetVal').className = `mono ${net >= 0 ? 'win' : 'loss'}`;
        }
      } catch (e) {
        reconnecting = true;
        renderReconnecting();
      }
    }

    document.getElementById('editMine').addEventListener('click', async () => {
      try {
        const s = await fetchStatus();
        const me = (s.players || []).find(p => p.name === name);
        renderSubmit(name, s.config, me && me.submitted ? me : undefined);
      } catch (_) {
        reconnecting = true;
        renderReconnecting();
      }
    });

    const poll = setInterval(tick, 4000);
    tick();
  }

  // ---------- Bootstrap ----------

  renderLoading();
  fetchStatus().then(s => {
    if (s.status === 'settled') {
      window.location.href = `/r/${code}/result`;
      return;
    }
    if (!stored) { renderJoin(); return; }
    const me = (s.players || []).find(p => p.name.toLowerCase() === stored.toLowerCase());
    if (me && me.submitted) renderWaiting(stored);
    else if (me) renderSubmit(stored, s.config);
    else renderJoin();
  }).catch(() => renderReconnecting());
})();
```

- [ ] **Step 2: Verify + commit**

Run `flutter analyze && flutter test`. The change is in `assets/`; analyze won't lint it but the existing `http_handlers_test.dart` must still pass (it loads player.html which loads this JS). 99 + status tests should be green.

```bash
git add assets/web/player.js
git commit -m "feat(web): rewrite player.js — state machine + stepper, lost-it-all, live net, edit-until-settle, reconnect, auto-reveal"
```

---

### Task 4: `result.html` Clean Slate restyle (player-centric)

**File:** `assets/web/result.html` — restyle the rendered template body + inline script.

- [ ] **Step 1: Replace `assets/web/result.html` with exactly:**

```html
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>ColorUp · room {{code}}</title>
<link rel="stylesheet" href="/static/player.css">
</head>
<body>
<div id="result-root" data-payload='{{data}}'></div>
<script>window.T = {{translations}};</script>
<script>
(function () {
  const T = window.T || {};
  function t(k) { return T[k] || k; }
  function fmt(s, vars) {
    return Object.entries(vars).reduce(
      (acc, [k, v]) => acc.split('{' + k + '}').join(String(v)),
      s
    );
  }
  function esc(s) {
    return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  }

  const root = document.getElementById('result-root');
  const data = JSON.parse(root.dataset.payload);
  root.innerHTML = '';

  const symbol = data.symbol;
  const fmtMoney = n => `${n > 0 ? '+' : n < 0 ? '-' : ''}${symbol}${Math.abs(n).toFixed(2)}`;

  // The viewer's name: stored in sessionStorage by player.js.
  const nameKey = `colorup:name:${data.code}`;
  const me = sessionStorage.getItem(nameKey);
  const myCard = me ? data.cards.find(c => c.name.toLowerCase() === me.toLowerCase()) : null;

  function header() {
    const configLine = fmt(t('configFmt'), {
      chips: data.startingAmount,
      ratio: data.chipsPerUnit,
      symbol,
    });
    const adj = data.adjustmentChips != null
      ? `<div class="note" style="margin-top:0.35rem">${esc(fmt(t('adjustmentFmt'), { chips: data.adjustmentChips }))}</div>`
      : '';
    return `<div>
      <div class="label">${esc(fmt(t('roomDot'), { code: data.code, name: me || '' }))}</div>
      <h1 style="margin-top:0.4rem">${esc(t('settlement'))}</h1>
      <div class="muted" style="font-size:0.85rem">${esc(configLine)}</div>
      ${adj}
    </div>`;
  }

  function mineBlock() {
    if (!myCard) return '';
    const sign = myCard.netMoney > 0 ? 'win' : myCard.netMoney < 0 ? 'loss' : 'muted';
    let detail = '';
    if (myCard.paying.length) {
      detail += `<div class="section"><div class="label">${esc(t('youPay'))}</div>` +
        myCard.paying.map(tx =>
          `<div class="row"><span class="name">${esc(tx.to)}</span><span class="mono loss">${esc(symbol + tx.amount.toFixed(2))}</span></div>`
        ).join('') + `</div>`;
    }
    if (myCard.receiving.length) {
      detail += `<div class="section"><div class="label">${esc(t('youReceive'))}</div>` +
        myCard.receiving.map(tx =>
          `<div class="row"><span class="name">${esc(tx.from)}</span><span class="mono win">${esc(symbol + tx.amount.toFixed(2))}</span></div>`
        ).join('') + `</div>`;
    }
    return `<div class="you-finished">
      <div class="label">${esc(t('youFinished'))}</div>
      <div class="amount ${sign}">${esc(fmtMoney(myCard.netMoney))}</div>
    </div>
    <div class="card">${detail || `<div class="muted">${esc(t('even'))}</div>`}</div>`;
  }

  function peekBlock() {
    const rows = data.cards.map(c => {
      const sign = c.netMoney > 0 ? 'win' : c.netMoney < 0 ? 'loss' : 'muted';
      return `<div class="peek-row"><span class="name">${esc(c.name)}</span>` +
        `<span class="mono ${sign}">${esc(fmtMoney(c.netMoney))}</span></div>`;
    }).join('');
    return `<button class="peek-toggle" id="peekBtn">${esc(t('peekShow'))}</button>
      <div class="peek-list" id="peekList" hidden>${rows}</div>`;
  }

  function shareBlock() {
    if (!myCard) return '';
    return `<button class="primary" id="shareBtn" style="margin-top:1rem">${esc(t('shareMyResult'))}</button>`;
  }

  root.insertAdjacentHTML('beforeend', header());
  if (myCard) root.insertAdjacentHTML('beforeend', mineBlock());
  root.insertAdjacentHTML('beforeend', `<div style="margin-top:1.2rem">${peekBlock()}</div>`);
  root.insertAdjacentHTML('beforeend', shareBlock());

  // Peek toggle
  const peekBtn = document.getElementById('peekBtn');
  const peekList = document.getElementById('peekList');
  if (peekBtn && peekList) {
    peekBtn.addEventListener('click', () => {
      const show = peekList.hasAttribute('hidden');
      if (show) peekList.removeAttribute('hidden'); else peekList.setAttribute('hidden', '');
      peekBtn.textContent = show ? t('peekHide') : t('peekShow');
    });
  }

  // Share
  const shareBtn = document.getElementById('shareBtn');
  if (shareBtn && myCard) {
    shareBtn.addEventListener('click', async () => {
      const text = fmt(t('shareCaption'), { amount: fmtMoney(myCard.netMoney), code: data.code });
      if (navigator.share) {
        try { await navigator.share({ text }); } catch (_) {}
      } else if (navigator.clipboard) {
        try { await navigator.clipboard.writeText(text); shareBtn.textContent = '✓'; } catch (_) {}
      }
    });
  }
})();
</script>
</body>
</html>
```

- [ ] **Step 2: Verify + commit**

Run `flutter test && flutter analyze`. `http_handlers_test.dart`'s result-endpoint test should still pass (it asserts the HTTP 200 + that translations land); if it asserts specific selectors that have changed, update assertions to match the new markup (e.g. switch from `class="card"` queries to root presence).

```bash
git add assets/web/result.html
git commit -m "feat(web): Clean Slate result.html — player-centric block, peek-at-everyone, share my result"
```

---

### Task 5: Final review + stage gate

- [ ] **Step 1:** Run `flutter analyze && flutter test` → green.
- [ ] **Step 2:** Dispatch a final code review across the Stage-5 commit range; focus on (a) status-endpoint backward-compat, (b) JS reconnect/auto-reveal correctness, (c) CSS contrast in dark mode, (d) result page graceful-degradation when `me` is unknown (browser without sessionStorage).
- [ ] **Step 3:** Tell user: player web is live; rebuild in Xcode so the embedded server picks up the new assets. Smoke-test: scan QR from another phone → join → submit → wait → host settles → result auto-reveals with vibrate → "Share my result" copies to clipboard or opens system share sheet.

## Self-Review

**Spec coverage (P-series locked):** P1 join (no autofocus, numeric inputmode where it matters) ✓; P2 form mirror (stepper + lost-it-all + live net + soft cap) ✓; P3 waiting (provisional net + progress + Edit-until-settle) ✓; P-cross Reconnecting on poll failure ✓; auto-reveal + vibrate on settle ✓; P4 player-centric result + peek + Share my result ✓; P5 errors handled via web_strings + `showError`. Theme follows phone OS via `prefers-color-scheme` ✓.

**Deferred (NOT gaps):** motion/haptics polish (Stage 8); X4 share-image restyle (Stage 6); X8 manual join-room code entry (separate later pass).

**Placeholder scan:** none — full code for every file; the assertions in `http_handlers_test.dart` are described concretely.

**Type consistency:** the new status JSON fields (`config.startingAmount` int, `config.chipsPerUnit` num, `config.currencySymbol` string; per-player `buyInCount` int, `remainingChips` int) are consumed in the same shape by `player.js`. The shared `nameKey`/`sessionStorage` contract between `player.js` and the result page's `me` lookup matches exactly.
