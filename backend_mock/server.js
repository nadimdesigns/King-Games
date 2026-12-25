// Mock backend for the game-provider layer. NO dependencies: `node backend_mock/server.js`
//
// It plays both roles so the whole flow can be tried without a real provider:
//   0. LOGIN         : POST /v1/auth/register, /v1/auth/login, /v1/auth/logout, GET /v1/me  (demo user 01700000000 / demo123)
//   1. YOUR backend  : GET /v1/games, POST /v1/games/launch, GET /v1/wallet   (called by the Flutter app, Bearer token)
//   2. THE PROVIDER  : /demo-game/:id (a page standing in for the game) which calls the seamless-wallet endpoints
//                      POST /provider/wallet/{balance,bet,win,rollback}       (called by the provider, HMAC signed)
//
// Real providers differ in field names and signing details; replace the bodies, keep the shape.
// The secret below is a development placeholder. In production it lives in the backend's environment, never in the app.
const http = require('http');
const crypto = require('crypto');
const { URL } = require('url');

const PORT = Number(process.env.PORT || 8787);
const PROVIDER_SECRET = process.env.PROVIDER_SECRET || 'dev-only-change-me';
const APP_TOKEN = process.env.APP_TOKEN || 'demo-token'; // a ready-made token for the demo user, handy for curl

const GAMES = [
  { id: 'demo_slot', name: 'Demo Slot', category: 'slots', provider: 'mock' },
  { id: 'demo_fishing', name: 'Demo Fishing', category: 'fishing', provider: 'mock' },
  { id: 'demo_cards', name: 'Demo Cards', category: 'table', provider: 'mock' },
];

// ---- in-memory "database" ----
const wallets = { 'player-1': 1000.0 };
const users = new Map(); // phone -> { id, name, salt, hash }
const tokens = new Map(); // bearer token -> playerId
const fails = new Map(); // phone -> { count, until }  (login throttling)
let nextId = 2;

function hashPassword(password, salt) { return crypto.scryptSync(password, salt, 32).toString('hex'); }
function addUser(phone, name, password, id) {
  const salt = crypto.randomBytes(16).toString('hex');
  users.set(phone, { id, name, salt, hash: hashPassword(password, salt) });
  if (wallets[id] === undefined) wallets[id] = 1000.0;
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
  const out = handler(s.playerId, body);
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
      const id = `player-${nextId++}`;
      addUser(phone, name, b.password, id);
      return send(res, 201, { token: newToken(id), name, id });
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
      fails.delete(phone);
      return send(res, 200, { token: newToken(u.id), name: u.name, id: u.id });
    }
    if (path === '/v1/me' && req.method === 'GET') {
      const p = appAuth(req);
      const u = p && userById(p);
      return u ? send(res, 200, { name: u.name, id: u.id }) : send(res, 401, { error: 'unauthorized' });
    }
    if (path === '/v1/auth/logout' && req.method === 'POST') {
      tokens.delete(bearer(req));
      return send(res, 200, { ok: true });
    }

    // ---------- app-facing ----------
    if (path === '/v1/games' && req.method === 'GET') {
      if (!appAuth(req)) return send(res, 401, { error: 'unauthorized' });
      return send(res, 200, { games: GAMES });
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
      if (!GAMES.some((g) => g.id === body.gameId)) return send(res, 404, { error: 'unknown game' });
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

    // ---------- provider-facing (seamless wallet) ----------
    if (path.startsWith('/provider/wallet/') && req.method === 'POST') {
      const raw = await readBody(req);
      const op = path.split('/').pop();
      return providerCall(req, res, raw, (player, b) => {
        const amount = Number(b.amount || 0);
        if (op === 'balance') return { status: 'OK', balance: wallets[player] };
        if (!(amount >= 0)) return { status: 'BAD_AMOUNT' };
        if (op === 'bet') {
          if (wallets[player] < amount) return { status: 'INSUFFICIENT_FUNDS', balance: wallets[player] };
          wallets[player] = round(wallets[player] - amount);
        } else if (op === 'win' || op === 'rollback') {
          wallets[player] = round(wallets[player] + amount); // rollback gives a bet back
        } else return { status: 'UNKNOWN_OP' };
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

server.listen(PORT, () => console.log(`mock backend on http://0.0.0.0:${PORT}  (app token: ${APP_TOKEN})`));
