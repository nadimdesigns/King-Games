// Mock backend for the game-provider layer. NO dependencies: `node backend_mock/server.js`
//
// It plays both roles so the whole flow can be tried without a real provider:
//   0. LOGIN         : POST /v1/auth/register, /v1/auth/login, /v1/auth/logout, GET /v1/me  (demo user 01700000000 / demo123)
//   1. YOUR backend  : GET /v1/games, POST /v1/games/launch, GET /v1/wallet   (called by the Flutter app, Bearer token)
//   2. THE PROVIDER  : /demo-game/:id (a page standing in for the game) which calls the seamless-wallet endpoints
//                      POST /provider/wallet/{balance,bet,win,rollback}       (called by the provider, HMAC signed)
//   3. ADMIN PANEL   : http://localhost:8787/admin  (see admin.js; login admin / admin123 unless ADMIN_USER / ADMIN_PASS are set)
//   4. REFERRALS     : every player gets a code; a friend who registers with it gets a bonus, and the referrer is paid
//                      when that friend makes a qualifying deposit (POST /v1/deposits). GET /v1/referral shows a player's code and friends.
//
// Real providers differ in field names and signing details; replace the bodies, keep the shape.
// The secret below is a development placeholder. In production it lives in the backend's environment, never in the app.
const http = require('http');
const crypto = require('crypto');
const { URL } = require('url');
const admin = require('./admin');

const PORT = Number(process.env.PORT || 8787);
const PROVIDER_SECRET = process.env.PROVIDER_SECRET || 'dev-only-change-me';
const APP_TOKEN = process.env.APP_TOKEN || 'demo-token'; // a ready-made token for the demo user, handy for curl

const GAMES = [
  { id: 'demo_slot', name: 'Demo Slot', category: 'slots', provider: 'mock', enabled: true },
  { id: 'demo_fishing', name: 'Demo Fishing', category: 'fishing', provider: 'mock', enabled: true },
  { id: 'demo_cards', name: 'Demo Cards', category: 'table', provider: 'mock', enabled: true },
];
const publicGame = ({ enabled, ...g }) => g; // the app never sees the admin flag
const settings = { maintenance: false };
// Referral rules, editable in the admin panel. Amounts are play coins (the currency of the wallets below).
const referralSettings = { enabled: true, referrerReward: 100, refereeBonus: 50, minDeposit: 100 };
const deposits = []; // every deposit the app reported, oldest first (the app's money wallet is a demo: no payment gateway is involved)
const referrals = []; // one row per friend who registered with a code
const DEPOSIT_LIMITS = { min: 100, max: 50000 };
const DEPOSIT_METHODS = ['bkash', 'nagad', 'rocket', 'bank', 'demo'];
const ledger = []; // every change to a balance, oldest first. balance == sum of the signed rows of that player
const audit = []; // every admin action
const SIGNED = { bet: -1, win: 1, rollback: 1, adjust: 1, bonus: 1 };
function record(e) {
  const row = { id: ledger.length + 1, ts: Date.now(), gameId: '', sessionId: '', note: '', by: '', ...e };
  ledger.push(row);
  return row;
}

// ---- in-memory "database" ----
const wallets = {}; // playerId -> balance (addUser creates the wallet and writes the opening ledger row)
const users = new Map(); // phone -> { id, name, salt, hash, createdAt, banned, banReason, lastLogin }
const tokens = new Map(); // bearer token -> playerId
const fails = new Map(); // phone -> { count, until }  (login throttling)
let nextId = 2;

function hashPassword(password, salt) { return crypto.scryptSync(password, salt, 32).toString('hex'); }
const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no 0/O/1/I: easy to read out loud
function newReferralCode() {
  for (;;) {
    let c = 'BW';
    for (let i = 0; i < 6; i++) c += CODE_CHARS[crypto.randomInt(CODE_CHARS.length)];
    if (![...users.values()].some((u) => u.referralCode === c)) return c;
  }
}
const normCode = (c) => String(c || '').trim().toUpperCase().replace(/[^A-Z0-9]/g, '');
function userByCode(code) {
  if (!code) return null;
  for (const [phone, u] of users) if (u.referralCode === code) return { phone, ...u };
  return null;
}
function addUser(phone, name, password, id) {
  const salt = crypto.randomBytes(16).toString('hex');
  users.set(phone, { id, name, salt, hash: hashPassword(password, salt), createdAt: Date.now(), banned: false, banReason: '', lastLogin: null, referralCode: newReferralCode() });
  if (wallets[id] === undefined) {
    wallets[id] = 1000.0;
    record({ playerId: id, type: 'bonus', amount: 1000, balanceAfter: 1000, note: 'signup play coins' });
  }
}
addUser('01700000000', 'Demo Player', 'demo123', 'player-1');
tokens.set(APP_TOKEN, 'player-1');
const newToken = (id) => { const t = crypto.randomBytes(32).toString('hex'); tokens.set(t, id); return t; };
const normPhone = (p) => String(p || '').replace(/\D/g, '');
const txns = new Map(); // txnId -> stored response (idempotency)
const sessions = new Map(); // sessionId -> { playerId, gameId, expiresAt }

const sign = (body) => crypto.createHmac('sha256', PROVIDER_SECRET).update(body).digest('hex');
const send = (res, code, obj, type = 'application/json') => {
  res.writeHead(code, { 'Content-Type': type, 'Cache-Control': 'no-store' });
  res.end(type === 'application/json' ? JSON.stringify(obj) : obj);
};
const readBody = (req) => new Promise((ok) => { let b = ''; req.on('data', (c) => (b += c)); req.on('end', () => ok(b)); });

function bearer(req) {
  const h = req.headers.authorization || '';
  return h.startsWith('Bearer ') ? h.slice(7) : '';
}
function appAuth(req) {
  return tokens.get(bearer(req)) || null;
}
function userById(id) {
  for (const [phone, u] of users) if (u.id === id) return { phone, ...u };
  return null;
}

// Provider -> backend: verify signature, resolve the session, make every change idempotent by txnId.
function providerCall(req, res, raw, handler) {
  const given = req.headers['x-signature'] || '';
  const want = sign(raw);
  if (given.length !== want.length || !crypto.timingSafeEqual(Buffer.from(given), Buffer.from(want))) return send(res, 401, { status: 'BAD_SIGNATURE' });
  let body;
  try { body = JSON.parse(raw); } catch { return send(res, 400, { status: 'BAD_JSON' }); }
  const s = sessions.get(body.sessionId);
  if (!s || s.expiresAt < Date.now()) return send(res, 401, { status: 'BAD_SESSION' });
  if (body.txnId && txns.has(body.txnId)) return send(res, 200, txns.get(body.txnId)); // replay: same answer, no second change
  const out = handler(s.playerId, body, s);
  if (body.txnId && out.status === 'OK') txns.set(body.txnId, out);
  send(res, 200, out);
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, `http://${req.headers.host}`);
  const path = url.pathname;
  try {
    // ---------- login ----------
    if (path === '/v1/auth/register' && req.method === 'POST') {
      const b = JSON.parse((await readBody(req)) || '{}');
      const phone = normPhone(b.phone);
      const name = String(b.name || '').trim();
      if (!/^\d{10,11}$/.test(phone) || String(b.password || '').length < 6 || !name || name.length > 60) return send(res, 400, { error: 'invalid input' });
      if (users.has(phone)) return send(res, 409, { error: 'phone taken' });
      const code = normCode(b.referralCode);
      let referrer = null;
      if (code) {
        referrer = userByCode(code);
        if (!referrer) return send(res, 400, { error: 'unknown referral code' });
        if (!referralSettings.enabled) return send(res, 400, { error: 'referral program is off' });
      }
      const id = `player-${nextId++}`;
      addUser(phone, name, b.password, id);
      if (referrer) {
        const bonus = referralSettings.refereeBonus;
        if (bonus > 0) {
          wallets[id] = round(wallets[id] + bonus);
          record({ playerId: id, type: 'bonus', amount: bonus, balanceAfter: wallets[id], note: `referral bonus (code ${code})` });
        }
        referrals.push({ id: referrals.length + 1, ts: Date.now(), code, referrerId: referrer.id, refereeId: id, status: 'joined', bonus: bonus > 0 ? bonus : 0, reward: 0, rewardedAt: null, depositId: null, depositAmount: 0 });
      }
      return send(res, 201, { token: newToken(id), name, id, referralCode: users.get(phone).referralCode });
    }
    if (path === '/v1/auth/login' && req.method === 'POST') {
      const b = JSON.parse((await readBody(req)) || '{}');
      const phone = normPhone(b.phone);
      const f = fails.get(phone);
      if (f && f.count >= 5 && f.until > Date.now()) return send(res, 429, { error: 'too many attempts' });
      const u = users.get(phone);
      const ok = u && crypto.timingSafeEqual(Buffer.from(hashPassword(String(b.password || ''), u.salt)), Buffer.from(u.hash));
      if (!ok) {
        const n = (f && f.until > Date.now() ? f.count : 0) + 1;
        fails.set(phone, { count: n, until: Date.now() + 60 * 1000 });
        return send(res, 401, { error: 'invalid credentials' });
      }
      if (u.banned) return send(res, 403, { error: 'banned' });
      fails.delete(phone);
      u.lastLogin = Date.now();
      return send(res, 200, { token: newToken(u.id), name: u.name, id: u.id });
    }
    if (path === '/v1/me' && req.method === 'GET') {
      const p = appAuth(req);
      const u = p && userById(p);
      return u ? send(res, 200, { name: u.name, id: u.id, referralCode: u.referralCode }) : send(res, 401, { error: 'unauthorized' });
    }
    if (path === '/v1/auth/logout' && req.method === 'POST') {
      tokens.delete(bearer(req));
      return send(res, 200, { ok: true });
    }

    // ---------- deposits and referrals (app-facing) ----------
    if (path === '/v1/deposits' && req.method === 'POST') {
      const p = appAuth(req);
      if (!p) return send(res, 401, { error: 'unauthorized' });
      const b = JSON.parse((await readBody(req)) || '{}');
      const amount = Number(b.amount);
      const method = String(b.method || 'demo').toLowerCase();
      const clientRef = String(b.clientRef || '').slice(0, 64);
      if (!Number.isFinite(amount) || amount < DEPOSIT_LIMITS.min || amount > DEPOSIT_LIMITS.max || !DEPOSIT_METHODS.includes(method)) return send(res, 400, { error: 'invalid deposit' });
      const again = clientRef && deposits.find((d) => d.playerId === p && d.clientRef === clientRef);
      if (again) return send(res, 200, { deposit: depositView(again), referralRewarded: false }); // a retry of the same request: no second row
      const dep = { id: deposits.length + 1, ts: Date.now(), playerId: p, amount: round(amount), method, status: 'completed', clientRef, note: 'demo deposit: no payment was taken' };
      deposits.push(dep);
      return send(res, 201, { deposit: depositView(dep), referralRewarded: settleReferral(p, dep) });
    }
    if (path === '/v1/referral' && req.method === 'GET') {
      const p = appAuth(req);
      const u = p && userById(p);
      if (!u) return send(res, 401, { error: 'unauthorized' });
      const mine = referrals.filter((r) => r.referrerId === p);
      const earned = round(mine.reduce((a, r) => a + r.reward, 0));
      return send(res, 200, {
        enabled: referralSettings.enabled, code: u.referralCode, referrerReward: referralSettings.referrerReward, refereeBonus: referralSettings.refereeBonus, minDeposit: referralSettings.minDeposit,
        joined: mine.length, deposited: mine.filter((r) => r.status === 'rewarded').length, earned,
        invited: mine.slice().reverse().map((r) => ({ name: maskName((userById(r.refereeId) || {}).name), joinedAt: r.ts, status: r.status, reward: r.reward, rewardedAt: r.rewardedAt })),
      });
    }

    // ---------- app-facing ----------
    if (path === '/v1/games' && req.method === 'GET') {
      if (!appAuth(req)) return send(res, 401, { error: 'unauthorized' });
      if (settings.maintenance) return send(res, 503, { error: 'maintenance' });
      return send(res, 200, { games: GAMES.filter((g) => g.enabled).map(publicGame) });
    }
    if (path === '/v1/wallet' && req.method === 'GET') {
      const p = appAuth(req);
      if (!p) return send(res, 401, { error: 'unauthorized' });
      return send(res, 200, { balance: wallets[p], currency: 'PLAY' });
    }
    if (path === '/v1/games/launch' && req.method === 'POST') {
      const p = appAuth(req);
      if (!p) return send(res, 401, { error: 'unauthorized' });
      const body = JSON.parse((await readBody(req)) || '{}');
      const game = GAMES.find((g) => g.id === body.gameId);
      if (!game) return send(res, 404, { error: 'unknown game' });
      if (settings.maintenance || !game.enabled) return send(res, 503, { error: 'maintenance' });
      if (wallets[p] <= 0) return send(res, 402, { error: 'insufficient funds' });
      const sessionId = crypto.randomUUID();
      const expiresAt = Date.now() + 5 * 60 * 1000;
      sessions.set(sessionId, { playerId: p, gameId: body.gameId, expiresAt: Date.now() + 2 * 60 * 60 * 1000 });
      // (a real backend would also bind the session to this player's token and revoke it on logout)
      const base = `http://${req.headers.host}`;
      // A real backend calls the provider's "launch game" API here (signed with the provider key) and relays the URL it returns.
      const gameUrl = `${base}/demo-game/${body.gameId}?session=${sessionId}&lang=${encodeURIComponent(body.lang || 'en')}`;
      return send(res, 200, { url: gameUrl, sessionId, expiresAt: new Date(expiresAt).toISOString(), orientation: 'portrait' });
    }

    // ---------- admin panel ----------
    if (path === '/admin' || path.startsWith('/admin/')) {
      if (await admin.handle(ctx, req, res, url)) return;
    }

    // ---------- provider-facing (seamless wallet) ----------
    if (path.startsWith('/provider/wallet/') && req.method === 'POST') {
      const raw = await readBody(req);
      const op = path.split('/').pop();
      return providerCall(req, res, raw, (player, b, sess) => {
        const amount = Number(b.amount || 0);
        if (op === 'balance') return { status: 'OK', balance: wallets[player] };
        if (!(amount >= 0) || !Number.isFinite(amount)) return { status: 'BAD_AMOUNT' };
        if (op === 'bet') {
          if (userById(player).banned) return { status: 'PLAYER_BLOCKED' };
          if (wallets[player] < amount) return { status: 'INSUFFICIENT_FUNDS', balance: wallets[player] };
          wallets[player] = round(wallets[player] - amount);
        } else if (op === 'win' || op === 'rollback') {
          wallets[player] = round(wallets[player] + amount); // rollback gives a bet back
        } else return { status: 'UNKNOWN_OP' };
        record({ playerId: player, type: op, amount, balanceAfter: wallets[player], gameId: sess.gameId, sessionId: b.sessionId, note: b.txnId || '' });
        return { status: 'OK', balance: wallets[player] };
      });
    }

    // ---------- demo "game" page, signs its own calls like a provider would ----------
    if (path.startsWith('/demo-game/') && req.method === 'GET') return send(res, 200, demoPage(url), 'text/html; charset=utf-8');
    if (path === '/demo-sign' && req.method === 'POST') {
      // The demo page has no secret; this endpoint signs for it. A real provider signs on its own servers.
      return send(res, 200, { signature: sign(await readBody(req)) });
    }
    send(res, 404, { error: 'not found' });
  } catch (e) {
    send(res, 500, { error: String(e.message || e) });
  }
});

const round = (n) => Math.round(n * 100) / 100;
const depositView = (d) => ({ id: d.id, ts: d.ts, amount: d.amount, method: d.method, status: d.status });
const maskName = (n) => {
  const w = String(n || 'Player').trim().split(/\s+/);
  return w.length > 1 ? `${w[0]} ${w[1][0]}.` : w[0];
};

// A friend's first qualifying deposit pays the person who referred them, once.
function settleReferral(refereeId, dep) {
  const r = referrals.find((x) => x.refereeId === refereeId && x.status === 'joined');
  if (!r || !referralSettings.enabled || dep.amount < referralSettings.minDeposit) return false;
  const referrer = userById(r.referrerId);
  r.depositId = dep.id;
  r.depositAmount = dep.amount;
  r.rewardedAt = Date.now();
  if (!referrer || referrer.banned) { r.status = 'blocked'; return false; } // no payout to a banned account
  const reward = referralSettings.referrerReward;
  r.status = 'rewarded';
  r.reward = reward;
  if (reward > 0) {
    wallets[r.referrerId] = round(wallets[r.referrerId] + reward);
    record({ playerId: r.referrerId, type: 'bonus', amount: reward, balanceAfter: wallets[r.referrerId], note: `referral reward: ${refereeId} deposited` });
  }
  return true;
}

// Everything the admin module may touch.
const ctx = { users, wallets, tokens, sessions, ledger, audit, settings, referralSettings, deposits, referrals, DEPOSIT_LIMITS, DEPOSIT_METHODS, games: GAMES, publicGame, SIGNED, record, userById, hashPassword, send, readBody, round, normPhone, fails };

function demoPage(url) {
  const session = url.searchParams.get('session') || '';
  const id = url.pathname.split('/').pop();
  return `<!doctype html><meta name=viewport content="width=device-width,initial-scale=1"><title>${id}</title>
<body style="font-family:sans-serif;background:#10131f;color:#fff;text-align:center;padding:24px">
<h2>${id}</h2><p>This page stands in for a provider's game.</p>
<h1 id=bal>…</h1><p id=msg></p>
<button onclick="play()" style="font-size:20px;padding:14px 28px">BET 10</button>
<button onclick="leave()" style="font-size:20px;padding:14px 28px">EXIT</button>
<script>
const S=${JSON.stringify(session)};
async function call(op,extra){
  const raw=JSON.stringify(Object.assign({sessionId:S,txnId:crypto.randomUUID()},extra));
  const sig=(await (await fetch('/demo-sign',{method:'POST',body:raw})).json()).signature;
  return (await fetch('/provider/wallet/'+op,{method:'POST',headers:{'X-Signature':sig},body:raw})).json();
}
async function refresh(){const r=await call('balance',{});document.getElementById('bal').textContent=r.balance}
async function play(){
  const b=await call('bet',{amount:10}); if(b.status!=='OK'){msg.textContent=b.status;return}
  const win=Math.random()<.4?20:0; if(win){await call('win',{amount:win})}
  msg.textContent=win?'You won '+win:'No win'; refresh();
}
function leave(){ if(window.KingApp) KingApp.postMessage('close'); else location.href='kinggames://close'; }
refresh();
</script>`;
}

if (require.main === module) {
  server.listen(PORT, () => {
    console.log(`mock backend on http://0.0.0.0:${PORT}  (app token: ${APP_TOKEN})`);
    console.log(`admin panel:  http://localhost:${PORT}/admin  (user ${admin.ADMIN_USER}${admin.usingDefaultPassword ? ', DEFAULT password admin123: development only!' : ''})`);
  });
}
module.exports = { server, ctx };
