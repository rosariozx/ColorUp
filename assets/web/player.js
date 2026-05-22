(function () {
  const T = window.T || {};
  function t(key) { return T[key] || key; }
  function fmt(tmpl, vars) {
    return Object.entries(vars).reduce(
      (acc, [k, v]) => acc.split('{' + k + '}').join(String(v)),
      tmpl
    );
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
    return res.json();
  }

  function escapeHtml(s) {
    return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  }

  function renderLoading() {
    clear();
    root.appendChild(el(`<div class="muted">${escapeHtml(t('loading'))}</div>`));
  }

  function renderJoin() {
    clear();
    root.appendChild(el(`<div>
      <div class="label">${escapeHtml(t('room'))}</div>
      <div class="code">${escapeHtml(code)}</div>
      <h1 style="margin-top:1rem">${escapeHtml(t('yourName'))}</h1>
      <div class="field">
        <input id="name" maxlength="24" autofocus placeholder="${escapeHtml(t('displayName'))}">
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
      renderSubmit(name);
    });
  }

  function renderSubmit(name) {
    clear();
    root.appendChild(el(`<div>
      <div class="label">${escapeHtml(code + ' · ' + name)}</div>
      <h1 style="margin-top:0.4rem">${escapeHtml(t('yourNumbers'))}</h1>
      <div class="field">
        <div class="label">${escapeHtml(t('numberOfBuyIns'))}</div>
        <input type="number" id="buyIns" min="1" value="1">
      </div>
      <div class="field">
        <div class="label">${escapeHtml(t('remainingChips'))}</div>
        <input type="number" id="remaining" min="0" placeholder="0">
      </div>
      <button class="primary" id="submit">${escapeHtml(t('submit'))}</button>
      <div class="error"></div>
    </div>`));
    document.getElementById('submit').addEventListener('click', async () => {
      const buyInCount = Number(document.getElementById('buyIns').value);
      const remainingChips = Number(document.getElementById('remaining').value);
      const r = await post('/api/submit', { code, name, buyInCount, remainingChips });
      if (!r.ok) return showError(r.error);
      renderWaiting(name);
    });
  }

  function renderWaiting(name) {
    clear();
    root.appendChild(el(`<div>
      <div class="label">${escapeHtml(code + ' · ' + name)}</div>
      <h1>${escapeHtml(t('submitted'))}</h1>
      <p class="muted">${escapeHtml(t('waitingForHost'))}</p>
    </div>`));
    const poll = setInterval(async () => {
      const s = await fetchStatus();
      if (s.status === 'settled') {
        clearInterval(poll);
        window.location.href = `/r/${code}/result`;
      }
    }, 5000);
  }

  // Bootstrap
  renderLoading();
  if (stored) {
    fetchStatus().then(s => {
      if (s.status === 'settled') {
        window.location.href = `/r/${code}/result`;
        return;
      }
      const me = (s.players || []).find(p => p.name.toLowerCase() === stored.toLowerCase());
      if (me && me.submitted) renderWaiting(stored);
      else if (me) renderSubmit(stored);
      else renderJoin();
    });
  } else {
    renderJoin();
  }
})();
