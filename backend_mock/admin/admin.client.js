'use strict';
// KING GAMES admin panel. No dependencies. Everything that came from the server is inserted with textContent, never as HTML.
(() => {
  const app = document.getElementById('app');
  const KEY = 'king_admin_token';
  let token = sessionStorage.getItem(KEY) || '';
  let user = '';
  let view = 'dashboard';

  const h = (tag, attrs, ...kids) => {
    const e = document.createElement(tag);
    for (const [k, v] of Object.entries(attrs || {})) {
      if (k === 'class') e.className = v;
      else if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
      else if (v === true) e.setAttribute(k, '');
      else if (v !== false && v != null) e.setAttribute(k, v);
    }
    for (const k of kids.flat()) if (k != null && k !== false) e.append(k.nodeType ? k : document.createTextNode(String(k)));
    return e;
  };
  const svg = (tag, attrs, ...kids) => {
    const e = document.createElementNS('http://www.w3.org/2000/svg', tag);
    for (const [k, v] of Object.entries(attrs || {})) e.setAttribute(k, v);
    for (const k of kids) if (k != null) e.append(k.nodeType ? k : document.createTextNode(String(k)));
    return e;
  };
  const COINS_PER_TAKA = 10; // display only, must match kCoinsPerTaka in the app
  const fmt = (n) => (n == null ? '–' : Number(n).toLocaleString(undefined, { maximumFractionDigits: 2 }));
  const when = (t) => (t ? new Date(t).toLocaleString() : '–');

  async function api(path, opt = {}) {
    const res = await fetch('/admin/api' + path, {
      method: opt.method || 'GET',
      headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: 'Bearer ' + token } : {}) },
      body: opt.body ? JSON.stringify(opt.body) : undefined,
    });
    if (res.status === 401 && path !== '/login') { signOutLocal(); throw new Error('Session ended'); }
    const type = res.headers.get('content-type') || '';
    const data = type.includes('json') ? await res.json() : await res.text();
    if (!res.ok) throw new Error((data && data.error) || 'Request failed (' + res.status + ')');
    return data;
  }

  function signOutLocal() { token = ''; sessionStorage.removeItem(KEY); renderLogin(); }

  // ---------------------------------------------------------------- theme (light / dark)
  const THEME_KEY = 'bw-admin-theme';
  const prefersLight = () => window.matchMedia && window.matchMedia('(prefers-color-scheme: light)').matches;
  let theme = localStorage.getItem(THEME_KEY) || (prefersLight() ? 'light' : 'dark');
  const applyTheme = () => { document.documentElement.setAttribute('data-theme', theme); };
  applyTheme();
  const themeLabel = () => (theme === 'light' ? 'Dark mode' : 'Light mode');
  function themeButton(cls) {
    const b = h('button', { class: cls, type: 'button', 'data-theme-toggle': '1' }, themeLabel());
    b.onclick = () => { theme = theme === 'light' ? 'dark' : 'light'; localStorage.setItem(THEME_KEY, theme); applyTheme(); document.querySelectorAll('[data-theme-toggle]').forEach((x) => { x.textContent = themeLabel(); }); };
    return b;
  }

  // ---------------------------------------------------------------- login
  function renderLogin(msg) {
    const err = h('div', { class: 'err' }, msg || '');
    const u = h('input', { autocomplete: 'username', placeholder: 'admin' });
    const p = h('input', { type: 'password', autocomplete: 'current-password' });
    const go = async (ev) => {
      ev.preventDefault();
      err.textContent = '';
      try {
        const r = await api('/login', { method: 'POST', body: { username: u.value, password: p.value } });
        token = r.token; user = r.user; sessionStorage.setItem(KEY, token);
        renderShell();
      } catch (e) { err.textContent = e.message; }
    };
    app.replaceChildren(h('div', { class: 'login' }, h('form', { class: 'card', onsubmit: go },
      h('div', { class: 'brand' }, 'KING ', h('span', null, 'GAMES'), ' · Admin'),
      h('label', null, 'Username', u), h('label', null, 'Password', p), err,
      h('button', { class: 'btn', type: 'submit' }, 'Sign in'),
      themeButton('btn ghost'))));
    u.focus();
  }

  // ---------------------------------------------------------------- shell
  const NAV = [['dashboard', 'Dashboard'], ['users', 'Users'], ['transactions', 'Transactions'], ['deposits', 'Deposits'], ['referrals', 'Referrals'], ['games', 'Games'], ['audit', 'Audit log'], ['settings', 'Settings']];
  let content;
  function renderShell() {
    content = h('main', { class: 'main' });
    const side = h('aside', { class: 'side' }, h('div', { class: 'brand' }, 'KING ', h('span', null, 'GAMES')),
      NAV.map(([id, label]) => h('button', { class: 'nav' + (id === view ? ' on' : ''), 'data-view': id, onclick: () => { view = id; renderShell(); } }, label)),
      h('div', { class: 'spacer' }),
      themeButton('nav'),
      h('button', { class: 'nav', onclick: async () => { try { await api('/logout', { method: 'POST' }); } catch (_) {} signOutLocal(); } }, 'Sign out' + (user ? ' (' + user + ')' : '')));
    app.replaceChildren(h('div', { class: 'shell' }, side, content));
    ({ dashboard, users, transactions, deposits, referrals, games, audit, settings })[view]();
  }
  const title = (t, ...right) => h('div', { class: 'top' }, h('h1', null, t), h('div', { class: 'row' }, right));
  const failed = (e) => content.replaceChildren(h('div', { class: 'card err' }, e.message));
  const table = (cols, rows, onRow) => h('div', { class: 'scroll' }, h('table', null,
    h('thead', null, h('tr', null, cols.map(([, label, num]) => h('th', { class: num ? 'num' : '' }, label)))),
    h('tbody', null, rows.length ? rows.map((r) => h('tr', { class: onRow ? 'click' : '', onclick: onRow ? () => onRow(r) : null }, cols.map(([f, , num]) => { const v = f(r); return h('td', { class: num ? 'num' : '' }, v); }))) : h('tr', null, h('td', { colspan: cols.length, class: 'empty' }, 'Nothing here yet')))));
  const pager = (d, go) => h('div', { class: 'pager' }, d.total + ' total',
    h('button', { class: 'btn ghost', disabled: d.page <= 1, onclick: () => go(d.page - 1) }, 'Prev'), 'Page ' + d.page + ' / ' + Math.max(1, Math.ceil(d.total / d.size)),
    h('button', { class: 'btn ghost', disabled: d.page * d.size >= d.total, onclick: () => go(d.page + 1) }, 'Next'));
  const amt = (v) => h('span', { class: v > 0 ? 'pos' : v < 0 ? 'neg' : '' }, (v > 0 ? '+' : '') + fmt(v));
  const SIGN = { bet: -1, win: 1, rollback: 1, adjust: 1, bonus: 1 };

  // ---------------------------------------------------------------- dashboard
  async function dashboard() {
    content.replaceChildren(title('Dashboard'));
    try {
      const s = await api('/stats');
      const card = (k, v, cls) => h('div', { class: 'stat' }, h('div', { class: 'k' }, k), h('div', { class: 'v ' + (cls || '') }, v));
      content.replaceChildren(...[title('Dashboard'),
        s.maintenance ? h('div', { class: 'banner' }, 'Maintenance mode is ON: players cannot open any game.') : null,
        h('div', { class: 'grid' }, card('Users', fmt(s.users)), card('Online now', fmt(s.online)), card('Banned', fmt(s.banned), s.banned ? 'bad' : ''),
          card('Player balances', fmt(s.totalBalance)), card('Rounds', fmt(s.rounds)), card('Staked', fmt(s.staked)), card('Paid out', fmt(s.paid)),
          card('Operator result', fmt(s.ggr), s.ggr >= 0 ? 'good' : 'bad'), card('RTP', s.rtp == null ? '–' : s.rtp + '%'),
          card('Deposits', fmt(s.deposits)), card('Deposited total (৳)', fmt(s.depositTotal)), card('Referrals paid', fmt(s.referralsRewarded) + ' of ' + fmt(s.referrals)), card('Referral rewards (coins)', fmt(s.referralPaid))),
        h('div', { class: 'two' },
          h('div', { class: 'card' }, h('h3', null, 'Last 7 days'), chart(s.days)),
          h('div', { class: 'card' }, h('h3', null, 'By game'), table([[(r) => r.name, 'Game'], [(r) => fmt(r.rounds), 'Rounds', 1], [(r) => fmt(r.staked), 'Staked', 1], [(r) => fmt(r.paid), 'Paid', 1]], s.byGame)))].filter(Boolean));
    } catch (e) { failed(e); }
  }
  function chart(days) {
    const W = 560, H = 210, pad = 28, max = Math.max(1, ...days.flatMap((d) => [d.staked, d.paid]));
    const bw = (W - pad * 2) / days.length, el = svg('svg', { class: 'chart', viewBox: `0 0 ${W} ${H}`, role: 'img', 'aria-label': 'Staked and paid per day' });
    days.forEach((d, i) => {
      const x = pad + i * bw, hs = ((H - pad * 2) * d.staked) / max, hp = ((H - pad * 2) * d.paid) / max;
      el.append(svg('rect', { x: x + bw * 0.12, y: H - pad - hs, width: bw * 0.34, height: hs, rx: 3, class: 'bar-a' }, svg('title', {}, d.day + ' staked ' + fmt(d.staked))),
        svg('rect', { x: x + bw * 0.52, y: H - pad - hp, width: bw * 0.34, height: hp, rx: 3, class: 'bar-b' }, svg('title', {}, d.day + ' paid ' + fmt(d.paid))),
        svg('text', { x: x + bw / 2, y: H - 8, 'text-anchor': 'middle', class: 'axis', 'font-size': 11 }, d.day.slice(5)));
    });
    return h('div', null, el, h('div', { class: 'legend' }, h('span', null, h('i', { class: 'a' }), 'Staked'), h('span', null, h('i', { class: 'b' }), 'Paid out')));
  }

  // ---------------------------------------------------------------- users
  let userQuery = '', userPage = 1, timer;
  async function users() {
    const list = h('div');
    const q = h('input', { placeholder: 'Search name, phone or id', value: userQuery, oninput: () => { clearTimeout(timer); timer = setTimeout(() => { userQuery = q.value; userPage = 1; load(); }, 250); } });
    content.replaceChildren(title('Users'), h('div', { class: 'card' }, h('div', { class: 'row' }, h('label', null, 'Search', q)), list));
    async function load() {
      try {
        const d = await api('/users?size=15&page=' + userPage + '&q=' + encodeURIComponent(userQuery));
        list.replaceChildren(table([[(r) => r.name, 'Name'], [(r) => r.phone, 'Phone'], [(r) => r.id, 'ID'], [(r) => fmt(r.balance), 'Balance', 1], [(r) => h('span', { class: 'pill ' + (r.banned ? 'no' : 'ok') }, r.banned ? 'Banned' : 'Active'), 'Status'], [(r) => when(r.lastLogin), 'Last login']], d.items, (r) => userModal(r.id, load)), pager(d, (p) => { userPage = p; load(); }));
      } catch (e) { list.replaceChildren(h('div', { class: 'err' }, e.message)); }
    }
    load();
  }
  async function userModal(id, refresh) {
    const box = h('div', { class: 'card' });
    const close = () => { modal.remove(); refresh && refresh(); };
    const modal = h('div', { class: 'modal', onclick: (e) => { if (e.target === modal) close(); } }, box);
    document.body.append(modal);
    async function draw() {
      try {
        const u = await api('/users/' + encodeURIComponent(id));
        const amount = h('input', { type: 'number', step: '0.01', placeholder: '+500 or -200' });
        const note = h('input', { placeholder: 'Reason (required)', maxlength: '200' });
        const reason = h('input', { placeholder: 'Reason (optional)', maxlength: '200' });
        const err = h('div', { class: 'err' });
        const act = async (fn) => { err.textContent = ''; try { await fn(); await draw(); } catch (e) { err.textContent = e.message; } };
        box.replaceChildren(
          h('div', { class: 'top' }, h('h2', null, u.name), h('button', { class: 'btn ghost', onclick: close }, 'Close')),
          h('div', { class: 'kv' }, kv('ID', u.id), kv('Phone', u.phone), kv('Balance', fmt(u.balance)), kv('Staked', fmt(u.staked)), kv('Paid', fmt(u.paid)), kv('Joined', when(u.createdAt)), kv('Last login', when(u.lastLogin)), kv('Status', u.banned ? 'Banned' + (u.banReason ? ': ' + u.banReason : '') : 'Active')),
          h('div', { class: 'card' }, h('h3', null, 'Adjust balance'), h('div', { class: 'row' }, h('label', null, 'Amount', amount), h('label', null, 'Note', note),
            h('button', { class: 'btn', onclick: () => act(() => api('/users/' + id + '/adjust', { method: 'POST', body: { amount: Number(amount.value), note: note.value } })) }, 'Apply'))),
          h('div', { class: 'card' }, h('h3', null, u.banned ? 'Unban player' : 'Ban player'), h('div', { class: 'row' }, u.banned ? null : h('label', null, 'Reason', reason),
            h('button', { class: 'btn ' + (u.banned ? '' : 'bad'), onclick: () => act(() => api('/users/' + id + '/ban', { method: 'POST', body: { banned: !u.banned, reason: reason.value } })) }, u.banned ? 'Unban' : 'Ban and sign out'))),
          err,
          h('h3', null, 'Recent activity'), ledgerTable(u.recent));
      } catch (e) { box.replaceChildren(h('div', { class: 'err' }, e.message), h('button', { class: 'btn ghost', onclick: close }, 'Close')); }
    }
    draw();
  }
  const kv = (k, v) => h('div', null, h('b', null, k), v);
  const ledgerTable = (rows) => table([[(r) => when(r.ts), 'Time'], [(r) => r.type, 'Type'], [(r) => amt((SIGN[r.type] || 0) * r.amount), 'Amount', 1], [(r) => fmt(r.balanceAfter), 'Balance', 1], [(r) => r.gameId || '–', 'Game'], [(r) => r.note || '', 'Note']], rows);

  // ---------------------------------------------------------------- transactions
  const tx = { type: '', player: '', game: '', page: 1 };
  async function transactions() {
    const type = h('select', { onchange: () => { tx.type = type.value; tx.page = 1; load(); } }, ['', 'bet', 'win', 'rollback', 'adjust', 'bonus'].map((t) => h('option', { value: t, selected: t === tx.type }, t || 'All types')));
    const player = h('input', { placeholder: 'e.g. player-1', value: tx.player, onchange: () => { tx.player = player.value.trim(); tx.page = 1; load(); } });
    const game = h('input', { placeholder: 'e.g. demo_slot', value: tx.game, onchange: () => { tx.game = game.value.trim(); tx.page = 1; load(); } });
    const qs = () => '&type=' + encodeURIComponent(tx.type) + '&player=' + encodeURIComponent(tx.player) + '&game=' + encodeURIComponent(tx.game);
    const list = h('div');
    const csv = h('button', { class: 'btn ghost', onclick: async () => {
      const text = await api('/transactions?format=csv' + qs());
      const a = h('a', { href: URL.createObjectURL(new Blob([text], { type: 'text/csv' })), download: 'transactions.csv' });
      document.body.append(a); a.click(); a.remove();
    } }, 'Export CSV');
    content.replaceChildren(title('Transactions', csv), h('div', { class: 'card' }, h('div', { class: 'row' }, h('label', null, 'Type', type), h('label', null, 'Player', player), h('label', null, 'Game', game)), list));
    async function load() {
      try {
        const d = await api('/transactions?size=20&page=' + tx.page + qs());
        list.replaceChildren(table([[(r) => when(r.ts), 'Time'], [(r) => r.playerId, 'Player'], [(r) => r.type, 'Type'], [(r) => amt((SIGN[r.type] || 0) * r.amount), 'Amount', 1], [(r) => fmt(r.balanceAfter), 'Balance', 1], [(r) => r.gameId || '–', 'Game'], [(r) => r.note || r.by || '', 'Note']], d.items), pager(d, (p) => { tx.page = p; load(); }));
      } catch (e) { list.replaceChildren(h('div', { class: 'err' }, e.message)); }
    }
    load();
  }

  // ---------------------------------------------------------------- deposits
  const saveCsv = async (path, name) => {
    const text = await api(path);
    const a = h('a', { href: URL.createObjectURL(new Blob([text], { type: 'text/csv' })), download: name });
    document.body.append(a); a.click(); a.remove();
  };
  const METHODS = { bkash: 'bKash', nagad: 'Nagad', rocket: 'Rocket', bank: 'Bank', demo: 'Demo' };
  const dep = { q: '', method: '', page: 1 };
  async function deposits() {
    const q = h('input', { placeholder: 'Player name, phone, id or deposit number', value: dep.q, onchange: () => { dep.q = q.value.trim(); dep.page = 1; load(); } });
    const method = h('select', { onchange: () => { dep.method = method.value; dep.page = 1; load(); } }, ['', ...Object.keys(METHODS)].map((m) => h('option', { value: m, selected: m === dep.method }, m ? METHODS[m] : 'All methods')));
    const qs = () => '&q=' + encodeURIComponent(dep.q) + '&method=' + encodeURIComponent(dep.method);
    const sum = h('p', { class: 'empty' });
    const list = h('div');
    const csv = h('button', { class: 'btn ghost', onclick: () => saveCsv('/deposits?format=csv' + qs(), 'deposits.csv') }, 'Export CSV');
    content.replaceChildren(title('Deposits', csv), h('div', { class: 'card' }, h('p', { class: 'empty' }, 'Reported by the app. There is no payment gateway yet, so these are demo deposits and no real money moved.'),
      h('div', { class: 'row' }, h('label', null, 'Search', q), h('label', null, 'Method', method)), sum, list));
    async function load() {
      try {
        const d = await api('/deposits?size=20&page=' + dep.page + qs());
        sum.textContent = d.total + ' deposits, total ৳' + fmt(d.sum) + ' (all pages)';
        list.replaceChildren(table([[(r) => '#' + r.id, 'No.'], [(r) => when(r.ts), 'Time'], [(r) => r.playerName + ' (' + r.playerId + ')', 'Player'], [(r) => r.phone, 'Phone'], [(r) => METHODS[r.method] || r.method, 'Method'], [(r) => amt(r.amount), 'Amount (৳)', 1], [(r) => h('span', { class: 'pill ok' }, r.status), 'Status']], d.items), pager(d, (p) => { dep.page = p; load(); }));
      } catch (e) { list.replaceChildren(h('div', { class: 'err' }, e.message)); }
    }
    load();
  }

  // ---------------------------------------------------------------- referrals
  const ref = { q: '', status: '', codePage: 1, friendPage: 1 };
  async function referrals() {
    content.replaceChildren(title('Referrals'));
    const rules = h('div', { class: 'card' });
    const codes = h('div', { class: 'card' });
    const friends = h('div', { class: 'card' });
    const q = h('input', { placeholder: 'Code, name, phone or player id', value: ref.q, onchange: () => { ref.q = q.value.trim(); ref.codePage = 1; ref.friendPage = 1; loadCodes(); loadFriends(); } });
    const status = h('select', { onchange: () => { ref.status = status.value; ref.friendPage = 1; loadFriends(); } }, [['', 'All statuses'], ['joined', 'Joined (no deposit yet)'], ['rewarded', 'Rewarded'], ['blocked', 'Blocked (banned referrer)']].map(([v, l]) => h('option', { value: v, selected: v === ref.status }, l)));
    content.append(rules, h('div', { class: 'card' }, h('div', { class: 'row' }, h('label', null, 'Search', q), h('label', null, 'Friend status', status))), codes, friends);

    async function loadRules() {
      try {
        const r = await api('/referral-settings');
        const on = h('input', { type: 'checkbox', checked: r.enabled });
        const referrer = h('input', { type: 'number', min: '0', max: '10000', step: '1', value: r.referrerReward });
        const friend = h('input', { type: 'number', min: '0', max: '10000', step: '1', value: r.refereeBonus });
        const min = h('input', { type: 'number', min: '0', max: '50000', step: '1', value: r.minDeposit });
        const err = h('div', { class: 'err' });
        const save = h('button', { class: 'btn', onclick: async () => {
          err.textContent = '';
          try { await api('/referral-settings', { method: 'POST', body: { enabled: on.checked, referrerReward: Number(referrer.value), refereeBonus: Number(friend.value), minDeposit: Number(min.value) } }); await loadRules(); } catch (e) { err.textContent = e.message; }
        } }, 'Save rules');
        rules.replaceChildren(h('h3', null, 'Referral program ', h('span', { class: 'pill ' + (r.enabled ? 'ok' : 'no') }, r.enabled ? 'On' : 'Off')),
          h('p', { class: 'empty' }, 'A friend who signs up with a code gets the friend bonus. The referrer gets the reward when that friend first deposits at least the minimum. Amounts are play coins; the minimum is in taka. Reference rate: ' + COINS_PER_TAKA + ' coins ≈ ৳1 (display only; coins have no cash value and cannot be withdrawn).'),
          h('div', { class: 'row' }, h('label', null, 'Program on', on), h('label', null, 'Referrer reward (coins)', referrer), h('label', null, 'Friend bonus (coins)', friend), h('label', null, 'Min. first deposit (৳)', min), save), err);
      } catch (e) { rules.replaceChildren(h('div', { class: 'err' }, e.message)); }
    }
    async function loadCodes() {
      try {
        const d = await api('/referral-codes?size=15&page=' + ref.codePage + '&q=' + encodeURIComponent(ref.q));
        const csv = h('button', { class: 'btn ghost', onclick: () => saveCsv('/referral-codes?format=csv&q=' + encodeURIComponent(ref.q), 'referral-codes.csv') }, 'Export CSV');
        codes.replaceChildren(h('div', { class: 'top' }, h('h3', null, 'Referral codes'), csv),
          table([[(r) => h('b', null, r.code), 'Code'], [(r) => r.name + ' (' + r.playerId + ')', 'Player'], [(r) => r.phone, 'Phone'], [(r) => r.referredBy || '–', 'Joined with code of'], [(r) => fmt(r.referred), 'Friends', 1], [(r) => fmt(r.rewarded), 'Deposited', 1], [(r) => fmt(r.earned), 'Earned (coins)', 1]], d.items), pager(d, (p) => { ref.codePage = p; loadCodes(); }));
      } catch (e) { codes.replaceChildren(h('div', { class: 'err' }, e.message)); }
    }
    async function loadFriends() {
      try {
        const d = await api('/referrals?size=15&page=' + ref.friendPage + '&q=' + encodeURIComponent(ref.q) + '&status=' + encodeURIComponent(ref.status));
        const csv = h('button', { class: 'btn ghost', onclick: () => saveCsv('/referrals?format=csv&q=' + encodeURIComponent(ref.q) + '&status=' + encodeURIComponent(ref.status), 'referrals.csv') }, 'Export CSV');
        friends.replaceChildren(h('div', { class: 'top' }, h('h3', null, 'Friends who used a code'), csv),
          h('p', { class: 'empty' }, d.total + ' friends, ' + fmt(d.paid) + ' coins paid to referrers (all pages)'),
          table([[(r) => when(r.ts), 'Joined'], [(r) => r.code, 'Code'], [(r) => r.referrerName + ' (' + r.referrerId + ')', 'Referrer'], [(r) => r.refereeName + ' (' + r.refereeId + ')', 'Friend'], [(r) => r.depositAmount ? fmt(r.depositAmount) : '–', 'First deposit (৳)', 1], [(r) => fmt(r.bonus), 'Friend bonus', 1], [(r) => fmt(r.reward), 'Reward', 1], [(r) => h('span', { class: 'pill ' + (r.status === 'rewarded' ? 'ok' : r.status === 'blocked' ? 'no' : '') }, r.status), 'Status']], d.items), pager(d, (p) => { ref.friendPage = p; loadFriends(); }));
      } catch (e) { friends.replaceChildren(h('div', { class: 'err' }, e.message)); }
    }
    loadRules(); loadCodes(); loadFriends();
  }

  // ---------------------------------------------------------------- games / audit / settings
  async function games() {
    content.replaceChildren(title('Games'));
    try {
      const d = await api('/games');
      const sw = (g) => h('button', { class: 'switch' + (g.enabled ? ' on' : ''), 'aria-label': (g.enabled ? 'Disable ' : 'Enable ') + g.name, onclick: async () => { try { await api('/games/' + g.id, { method: 'POST', body: { enabled: !g.enabled } }); games(); } catch (e) { failed(e); } } });
      content.replaceChildren(title('Games'), h('div', { class: 'card' }, h('p', { class: 'empty' }, 'A disabled game disappears from the app and cannot be launched.'), table([[(g) => g.name, 'Game'], [(g) => g.id, 'ID'], [(g) => g.category, 'Category'], [(g) => g.provider, 'Provider'], [(g) => h('span', null, sw(g)), 'Enabled']], d.games)));
    } catch (e) { failed(e); }
  }
  async function audit() {
    content.replaceChildren(title('Audit log'));
    let page = 1;
    const list = h('div');
    content.append(h('div', { class: 'card' }, list));
    async function load() {
      try {
        const d = await api('/audit?size=25&page=' + page);
        list.replaceChildren(table([[(r) => when(r.ts), 'Time'], [(r) => r.admin, 'Admin'], [(r) => r.action, 'Action'], [(r) => r.detail, 'Detail']], d.items), pager(d, (p) => { page = p; load(); }));
      } catch (e) { list.replaceChildren(h('div', { class: 'err' }, e.message)); }
    }
    load();
  }
  async function settings() {
    content.replaceChildren(title('Settings'));
    try {
      const s = await api('/settings');
      const sw = h('button', { class: 'switch' + (s.maintenance ? ' on' : ''), 'aria-label': 'Maintenance mode', onclick: async () => { try { await api('/settings', { method: 'POST', body: { maintenance: !s.maintenance } }); settings(); } catch (e) { failed(e); } } });
      content.replaceChildren(title('Settings'), h('div', { class: 'card' }, h('div', { class: 'row' }, h('div', null, h('h3', null, 'Maintenance mode'), h('p', { class: 'empty' }, 'When on, the app shows "under maintenance" instead of opening any game. Logins keep working.')), sw)));
    } catch (e) { failed(e); }
  }

  if (token) { user = ''; renderShell(); } else renderLogin();
})();
