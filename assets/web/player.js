(function () {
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

  function renderJoin() {
    clear();
    root.appendChild(el(`<div>
      <div class="label">Room</div>
      <div class="code">${code}</div>
      <h1 style="margin-top:1rem">Your name</h1>
      <div class="field">
        <input id="name" maxlength="24" autofocus placeholder="Display name">
      </div>
      <button class="primary" id="join">Join</button>
      <div class="error"></div>
    </div>`));
    document.getElementById('join').addEventListener('click', async () => {
      const name = document.getElementById('name').value.trim();
      if (!name) return showError('enter a name');
      const r = await post('/api/join', { code, name });
      if (!r.ok) return showError(r.error);
      sessionStorage.setItem(nameKey, name);
      renderSubmit(name);
    });
  }

  function renderSubmit(name) {
    clear();
    root.appendChild(el(`<div>
      <div class="label">Room ${code} · ${name}</div>
      <h1 style="margin-top:0.4rem">Your numbers</h1>
      <div class="field">
        <div class="label">Number of buy-ins</div>
        <input type="number" id="buyIns" min="1" value="1">
      </div>
      <div class="field">
        <div class="label">Remaining chips</div>
        <input type="number" id="remaining" min="0" placeholder="0">
      </div>
      <button class="primary" id="submit">Submit</button>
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
      <div class="label">Room ${code} · ${name}</div>
      <h1>Submitted</h1>
      <p class="muted">Waiting for the host to settle.</p>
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
