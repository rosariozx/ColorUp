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

  // The host can rename a player, so match current names first, then former
  // ones. A rename is stored because result.html reads the name from there.
  function findMe(players, name) {
    const lower = name.toLowerCase();
    const list = players || [];
    const me = list.find(p => p.name.toLowerCase() === lower)
      || list.find(p => (p.formerNames || []).some(n => n.toLowerCase() === lower));
    if (me && me.name !== name) sessionStorage.setItem(nameKey, me.name);
    return me;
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
      buyIns = Math.max(0, Math.min(20, n));
      bValue.textContent = String(buyIns);
      bMinus.disabled = buyIns <= 0;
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
      if (v === '' || isNaN(Number(v))) return showError(t('enterChipsValue'));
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
      <h1 id="inName" style="margin-top:0.6rem">${escapeHtml(fmt(t('youreInName'), { name }))}</h1>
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
        if (reconnecting) {
          // Resume from a network blip: tear down THIS poll and restart fresh
          // so we don't leak parallel intervals across reconnects.
          reconnecting = false;
          clearInterval(poll);
          renderWaiting(name);
          return;
        }
        // Before the settled redirect, so the result page sees a rename.
        const me = findMe(s.players, name);
        if (s.status === 'settled') {
          if (navigator.vibrate) navigator.vibrate(40);
          clearInterval(poll);
          window.location.href = `/r/${code}/result`;
          return;
        }
        // Defensive: if the user navigated away (e.g. tapped Edit) the DOM
        // nodes below are gone — bail rather than throw + bounce to reconnect.
        const progFill = document.getElementById('progFill');
        if (!progFill) { clearInterval(poll); return; }
        lastConfig = s.config;
        if (me && me.name !== name) {
          name = me.name;
          document.getElementById('inName').textContent = fmt(t('youreInName'), { name });
        }
        const active = (s.players || []).filter(p => !p.absent);
        const entered = active.filter(p => p.submitted).length;
        progFill.style.width = active.length === 0 ? '0%' : `${Math.round(100 * entered / active.length)}%`;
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
      // Stop the waiting poll before swapping the DOM out — otherwise the
      // next tick fires against missing nodes and the user gets bounced to
      // the Reconnecting screen mid-edit.
      clearInterval(poll);
      try {
        const s = await fetchStatus();
        const me = findMe(s.players, name);
        renderSubmit(me ? me.name : name, s.config, me && me.submitted ? me : undefined);
      } catch (_) {
        renderReconnecting();
      }
    });

    const poll = setInterval(tick, 4000);
    tick();
  }

  // ---------- Bootstrap ----------

  renderLoading();
  fetchStatus().then(s => {
    const me = stored ? findMe(s.players, stored) : undefined;
    if (s.status === 'settled') {
      window.location.href = `/r/${code}/result`;
      return;
    }
    if (me && me.submitted) renderWaiting(me.name);
    else if (me) renderSubmit(me.name, s.config);
    else renderJoin();
  }).catch(() => renderReconnecting());
})();
