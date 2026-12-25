// Admin panel for the mock backend: JSON API under /admin/api/* plus the static page under /admin.
// Own login (not a player account), own tokens, every state-changing action goes into the audit log.
// Like the rest of the mock it keeps everything in memory. A real admin needs a database, role-based access,
// two-factor login and an IP allow-list.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const ADMIN_USER = process.env.ADMIN_USER || 'admin';
const ADMIN_PASS = process.env.ADMIN_PASS || 'admin123'; // development placeholder
const usingDefaultPassword = !process.env.ADMIN_PASS;
const TOKEN_TTL = 8 * 60 * 60 * 1000;

const adminSalt = crypto.randomBytes(16);
const adminHash = crypto.scryptSync(ADMIN_PASS, adminSalt, 32);
const adminTokens = new Map(); // token -> { user, expires }
const adminFails = new Map(); // username -> { count, until }

const STATIC = {
  '/admin': ['index.html', 'text/html; charset=utf-8'],
  '/admin/': ['index.html', 'text/html; charset=utf-8'],
  '/admin/admin.js': ['admin.client.js', 'text/javascript; charset=utf-8'],
  '/admin/admin.css': ['admin.css', 'text/css; charset=utf-8'],
};
const SECURITY = {
  // The page only loads its own script and style; nothing inline, nothing from elsewhere.
  'Content-Security-Policy': "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; img-src 'self' data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'no-referrer',
  'Cache-Control': 'no-store',
};

const DAY = 24 * 60 * 60 * 1000;
const isoDay = (ts) => new Date(ts).toISOString().slice(0, 10);

function audit(ctx, adminUser, action, detail) {
  ctx.audit.push({ id: ctx.audit.length + 1, ts: Date.now(), admin: adminUser, action, detail });
}

function adminOf(req) {
  const h = req.headers.authorization || '';
  const t = h.startsWith('Bearer ') ? h.slice(7) : '';
  const s = adminTokens.get(t);
  if (!s) return null;
  if (s.expires < Date.now()) {
    adminTokens.delete(t);
    return null;
  }
  return { token: t, user: s.user };
}

const signed = (ctx, row) => (ctx.SIGNED[row.type] || 0) * row.amount;

function userView(ctx, phone, u) {
  return { id: u.id, name: u.name, phone, balance: ctx.wallets[u.id], banned: u.banned, banReason: u.banReason, createdAt: u.createdAt, lastLogin: u.lastLogin };
}
function findUser(ctx, id) {
  for (const [phone, u] of ctx.users) if (u.id === id) return [phone, u];
  return null;
}

function stats(ctx) {
  let bets = 0, wins = 0, rollbacks = 0, rounds = 0;
  const byGame = new Map();
  const byDay = new Map();
  const today = Date.now();
  for (let i = 6; i >= 0; i--) byDay.set(isoDay(today - i * DAY), { day: isoDay(today - i * DAY), staked: 0, paid: 0 });
  for (const r of ctx.ledger) {
    if (r.type !== 'bet' && r.type !== 'win' && r.type !== 'rollback') continue;
    const g = byGame.get(r.gameId) || { id: r.gameId, rounds: 0, staked: 0, paid: 0 };
    const d = byDay.get(isoDay(r.ts));
    if (r.type === 'bet') { bets += r.amount; rounds++; g.rounds++; g.staked += r.amount; if (d) d.staked += r.amount; }
    else { if (r.type === 'win') wins += r.amount; else rollbacks += r.amount; g.paid += r.amount; if (d) d.paid += r.amount; }
    byGame.set(r.gameId, g);
  }
  const staked = ctx.round(bets - rollbacks);
  const players = new Set(ctx.tokens.values());
  let totalBalance = 0;
  for (const v of Object.values(ctx.wallets)) totalBalance += v;
  return {
    users: ctx.users.size,
    banned: [...ctx.users.values()].filter((u) => u.banned).length,
    online: players.size,
    totalBalance: ctx.round(totalBalance),
    rounds,
    staked,
    paid: ctx.round(wins),
    ggr: ctx.round(staked - wins),
    rtp: staked > 0 ? ctx.round((wins / staked) * 100) : null,
    byGame: [...byGame.values()].map((g) => ({ ...g, staked: ctx.round(g.staked), paid: ctx.round(g.paid), name: (ctx.games.find((x) => x.id === g.id) || {}).name || g.id })),
    days: [...byDay.values()].map((d) => ({ ...d, staked: ctx.round(d.staked), paid: ctx.round(d.paid) })),
    maintenance: ctx.settings.maintenance,
  };
}

function page(list, q) {
  const size = Math.min(100, Math.max(1, Number(q.get('size')) || 20));
  const p = Math.max(1, Number(q.get('page')) || 1);
  return { total: list.length, page: p, size, items: list.slice((p - 1) * size, p * size) };
}

const csvCell = (v) => {
  let s = String(v ?? '');
  if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`; // spreadsheet formula injection
  return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
};

function filterLedger(ctx, q) {
  const type = q.get('type') || '', player = q.get('player') || '', game = q.get('game') || '';
  return ctx.ledger.filter((r) => (!type || r.type === type) && (!player || r.playerId === player) && (!game || r.gameId === game)).reverse();
}

async function json(ctx, req, res) {
  try {
    const raw = await ctx.readBody(req);
    const b = raw ? JSON.parse(raw) : {};
    return b && typeof b === 'object' && !Array.isArray(b) ? b : null;
  } catch {
    return null;
  }
}

// Returns true when the request was for the admin panel (and has been answered).
async function handle(ctx, req, res, url) {
  const p = url.pathname;
  const send = (code, obj, type, extra) => {
    if (type) {
      res.writeHead(code, { 'Content-Type': type, ...SECURITY, ...extra });
      res.end(obj);
    } else {
      res.writeHead(code, { 'Content-Type': 'application/json', ...SECURITY });
      res.end(JSON.stringify(obj));
    }
  };

  if (STATIC[p] && req.method === 'GET') {
    const [file, type] = STATIC[p]; // fixed list: no user-controlled file names reach the disk
    return send(200, fs.readFileSync(path.join(__dirname, 'admin', file)), type), true;
  }
  if (!p.startsWith('/admin/api/')) return send(404, { error: 'not found' }), true;
  const route = p.slice('/admin/api'.length);

  // ---- login ----
  if (route === '/login' && req.method === 'POST') {
    const b = await json(ctx, req, res);
    if (!b) return send(400, { error: 'invalid input' }), true;
    const user = String(b.username || '').slice(0, 60);
    const f = adminFails.get(user);
    if (f && f.count >= 5 && f.until > Date.now()) return send(429, { error: 'too many attempts' }), true;
    const given = crypto.scryptSync(String(b.password || ''), adminSalt, 32);
    const ok = user === ADMIN_USER && crypto.timingSafeEqual(given, adminHash);
    if (!ok) {
      const n = (f && f.until > Date.now() ? f.count : 0) + 1;
      adminFails.set(user, { count: n, until: Date.now() + 60 * 1000 });
      audit(ctx, user || '?', 'login_failed', '');
      return send(401, { error: 'invalid credentials' }), true;
    }
    adminFails.delete(user);
    const token = crypto.randomBytes(32).toString('hex');
    adminTokens.set(token, { user, expires: Date.now() + TOKEN_TTL });
    audit(ctx, user, 'login', '');
    return send(200, { token, user, expiresAt: new Date(Date.now() + TOKEN_TTL).toISOString() }), true;
  }

  const who = adminOf(req);
  if (!who) return send(401, { error: 'unauthorized' }), true;
  const q = url.searchParams;

  if (route === '/logout' && req.method === 'POST') {
    adminTokens.delete(who.token);
    audit(ctx, who.user, 'logout', '');
    return send(200, { ok: true }), true;
  }
  if (route === '/stats' && req.method === 'GET') return send(200, stats(ctx)), true;

  // ---- users ----
  if (route === '/users' && req.method === 'GET') {
    const term = (q.get('q') || '').trim().toLowerCase();
    const all = [...ctx.users.entries()]
      .filter(([phone, u]) => !term || phone.includes(term) || u.name.toLowerCase().includes(term) || u.id.toLowerCase().includes(term))
      .map(([phone, u]) => userView(ctx, phone, u))
      .sort((a, b) => b.createdAt - a.createdAt);
    return send(200, page(all, q)), true;
  }
  let m = route.match(/^\/users\/([\w-]+)$/);
  if (m && req.method === 'GET') {
    const f = findUser(ctx, m[1]);
    if (!f) return send(404, { error: 'unknown user' }), true;
    const rows = ctx.ledger.filter((r) => r.playerId === m[1]);
    let staked = 0, paid = 0;
    for (const r of rows) {
      if (r.type === 'bet') staked += r.amount;
      else if (r.type === 'win') paid += r.amount;
      else if (r.type === 'rollback') staked -= r.amount;
    }
    return send(200, { ...userView(ctx, f[0], f[1]), staked: ctx.round(staked), paid: ctx.round(paid), recent: rows.slice(-30).reverse() }), true;
  }
  m = route.match(/^\/users\/([\w-]+)\/adjust$/);
  if (m && req.method === 'POST') {
    const f = findUser(ctx, m[1]);
    if (!f) return send(404, { error: 'unknown user' }), true;
    const b = await json(ctx, req, res);
    const amount = b && Number(b.amount);
    const note = b && String(b.note || '').trim();
    if (!b || !Number.isFinite(amount) || amount === 0 || Math.abs(amount) > 1_000_000) return send(400, { error: 'amount must be a non-zero number up to 1,000,000' }), true;
    if (note.length < 3 || note.length > 200) return send(400, { error: 'a note of 3 to 200 characters is required' }), true;
    const next = ctx.round(ctx.wallets[m[1]] + amount);
    if (next < 0) return send(409, { error: 'balance cannot go below zero' }), true;
    ctx.wallets[m[1]] = next;
    const row = ctx.record({ playerId: m[1], type: 'adjust', amount: ctx.round(amount), balanceAfter: next, note, by: who.user });
    audit(ctx, who.user, 'adjust_balance', `${m[1]} ${amount > 0 ? '+' : ''}${ctx.round(amount)} (${note})`);
    return send(200, { balance: next, entry: row }), true;
  }
  m = route.match(/^\/users\/([\w-]+)\/ban$/);
  if (m && req.method === 'POST') {
    const f = findUser(ctx, m[1]);
    if (!f) return send(404, { error: 'unknown user' }), true;
    const b = await json(ctx, req, res);
    if (!b || typeof b.banned !== 'boolean') return send(400, { error: 'banned must be true or false' }), true;
    f[1].banned = b.banned;
    f[1].banReason = b.banned ? String(b.reason || '').slice(0, 200) : '';
    if (b.banned) {
      // Cut them off now: their app tokens and any open game sessions stop working.
      for (const [t, id] of ctx.tokens) if (id === m[1]) ctx.tokens.delete(t);
      for (const [sid, s] of ctx.sessions) if (s.playerId === m[1]) ctx.sessions.delete(sid);
    }
    audit(ctx, who.user, b.banned ? 'ban_user' : 'unban_user', `${m[1]}${f[1].banReason ? ` (${f[1].banReason})` : ''}`);
    return send(200, userView(ctx, f[0], f[1])), true;
  }

  // ---- ledger ----
  if (route === '/transactions' && req.method === 'GET') {
    const rows = filterLedger(ctx, q);
    if (q.get('format') === 'csv') {
      const head = 'id,time,player,type,amount,balance_after,game,session,note,by';
      const lines = rows.slice(0, 50000).map((r) => [r.id, new Date(r.ts).toISOString(), r.playerId, r.type, r.amount, r.balanceAfter, r.gameId, r.sessionId, r.note, r.by].map(csvCell).join(','));
      return send(200, [head, ...lines].join('\n'), 'text/csv; charset=utf-8', { 'Content-Disposition': 'attachment; filename="transactions.csv"' }), true;
    }
    return send(200, page(rows, q)), true;
  }

  // ---- games & settings ----
  if (route === '/games' && req.method === 'GET') return send(200, { games: ctx.games }), true;
  m = route.match(/^\/games\/([\w-]+)$/);
  if (m && req.method === 'POST') {
    const g = ctx.games.find((x) => x.id === m[1]);
    if (!g) return send(404, { error: 'unknown game' }), true;
    const b = await json(ctx, req, res);
    if (!b || typeof b.enabled !== 'boolean') return send(400, { error: 'enabled must be true or false' }), true;
    g.enabled = b.enabled;
    audit(ctx, who.user, b.enabled ? 'enable_game' : 'disable_game', g.id);
    return send(200, g), true;
  }
  if (route === '/settings' && req.method === 'GET') return send(200, ctx.settings), true;
  if (route === '/settings' && req.method === 'POST') {
    const b = await json(ctx, req, res);
    if (!b || typeof b.maintenance !== 'boolean') return send(400, { error: 'maintenance must be true or false' }), true;
    ctx.settings.maintenance = b.maintenance;
    audit(ctx, who.user, b.maintenance ? 'maintenance_on' : 'maintenance_off', '');
    return send(200, ctx.settings), true;
  }
  if (route === '/audit' && req.method === 'GET') return send(200, page([...ctx.audit].reverse(), q)), true;

  return send(404, { error: 'not found' }), true;
}

module.exports = { handle, ADMIN_USER, usingDefaultPassword };
