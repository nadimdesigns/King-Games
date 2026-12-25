// Run: node --test backend_mock/      (Node 20+, no dependencies)
const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { server, ctx } = require('./server');

let base;
test.before(async () => {
  await new Promise((ok) => server.listen(0, '127.0.0.1', ok));
  base = `http://127.0.0.1:${server.address().port}`;
});
test.after(() => server.close());

const call = async (path, { method = 'GET', body, token, headers } = {}) => {
  const r = await fetch(base + path, { method, headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), ...headers }, body: body === undefined ? undefined : typeof body === 'string' ? body : JSON.stringify(body) });
  const type = r.headers.get('content-type') || '';
  return { status: r.status, headers: r.headers, data: type.includes('json') ? await r.json() : await r.text() };
};
const adminLogin = async () => (await call('/admin/api/login', { method: 'POST', body: { username: 'admin', password: 'admin123' } })).data.token;
const register = async (n) => (await call('/v1/auth/register', { method: 'POST', body: { name: `Player ${n}`, phone: `0190000${String(n).padStart(4, '0')}`, password: 'secret1' } })).data;
const login = (n) => call('/v1/auth/login', { method: 'POST', body: { phone: `0190000${String(n).padStart(4, '0')}`, password: 'secret1' } });
const provider = async (op, sessionId, extra) => {
  const raw = JSON.stringify({ sessionId, txnId: crypto.randomUUID(), ...extra });
  const sig = crypto.createHmac('sha256', 'dev-only-change-me').update(raw).digest('hex');
  return (await call(`/provider/wallet/${op}`, { method: 'POST', body: raw, headers: { 'X-Signature': sig } })).data;
};
const play = async (token, gameId, bets) => {
  const l = await call('/v1/games/launch', { method: 'POST', token, body: { gameId } });
  for (const [bet, win] of bets) {
    assert.equal((await provider('bet', l.data.sessionId, { amount: bet })).status, 'OK');
    if (win) await provider('win', l.data.sessionId, { amount: win });
  }
  return l.data.sessionId;
};

test('the admin page is served with a strict CSP and nothing else on disk is reachable', async () => {
  const r = await call('/admin');
  assert.equal(r.status, 200);
  assert.match(r.headers.get('content-security-policy'), /script-src 'self'/);
  assert.doesNotMatch(r.headers.get('content-security-policy'), /unsafe-inline/);
  assert.equal(r.headers.get('x-content-type-options'), 'nosniff');
  assert.equal((await call('/admin/admin.js')).status, 200);
  for (const p of ['/admin/server.js', '/admin/..%2fserver.js', '/admin/admin.client.js', '/admin/api']) assert.equal((await call(p)).status, 404, p);
});

test('every admin call needs an admin token, and player tokens do not count', async () => {
  assert.equal((await call('/admin/api/stats')).status, 401);
  const player = await register(1);
  assert.equal((await call('/admin/api/stats', { token: player.token })).status, 401);
  assert.equal((await call('/admin/api/stats', { token: 'demo-token' })).status, 401);
  assert.equal((await call('/admin/api/login', { method: 'POST', body: { username: 'admin', password: 'nope' } })).status, 401);
  assert.equal((await call('/admin/api/login', { method: 'POST', body: 'not json' })).status, 400);
  assert.equal((await call('/admin/api/stats', { token: await adminLogin() })).status, 200);
});

test('admin login is throttled after five failures', async () => {
  const codes = [];
  for (let i = 0; i < 7; i++) codes.push((await call('/admin/api/login', { method: 'POST', body: { username: 'ghost', password: 'x' } })).status);
  assert.deepEqual(codes, [401, 401, 401, 401, 401, 429, 429]);
});

test('adjusting a balance is validated, written to the ledger and audited', async () => {
  const t = await adminLogin();
  const p = await register(2);
  const adj = (b) => call(`/admin/api/users/${p.id}/adjust`, { method: 'POST', token: t, body: b });
  assert.equal((await adj({ amount: 0, note: 'nothing' })).status, 400);
  assert.equal((await adj({ amount: 'ten', note: 'text' })).status, 400);
  assert.equal((await adj({ amount: 1e9, note: 'too much' })).status, 400);
  assert.equal((await adj({ amount: 50 })).status, 400); // note is required
  assert.equal((await adj({ amount: -5000, note: 'more than they have' })).status, 409);
  assert.equal((await call('/admin/api/users/nobody/adjust', { method: 'POST', token: t, body: { amount: 5, note: 'who' } })).status, 404);
  const ok = await adj({ amount: 250.5, note: 'goodwill' });
  assert.equal(ok.status, 200);
  assert.equal(ok.data.balance, 1250.5);
  assert.equal((await call('/v1/wallet', { token: p.token })).data.balance, 1250.5); // the player sees it
  const audit = (await call('/admin/api/audit', { token: t })).data.items;
  assert.ok(audit.some((a) => a.action === 'adjust_balance' && a.detail.includes(p.id) && a.admin === 'admin'));
});

test('stats, per-user totals and the ledger agree with what was played', async () => {
  const t = await adminLogin();
  const p = await register(3);
  await play(p.token, 'demo_slot', [[10, 25], [10, 0], [20, 5]]);
  const u = (await call(`/admin/api/users/${p.id}`, { token: t })).data;
  assert.equal(u.staked, 40);
  assert.equal(u.paid, 30);
  assert.equal(u.balance, 1000 - 40 + 30);
  const s = (await call('/admin/api/stats', { token: t })).data;
  const slot = s.byGame.find((g) => g.id === 'demo_slot');
  assert.ok(slot.rounds >= 3 && slot.staked >= 40);
  assert.equal(s.ggr, Math.round((s.staked - s.paid) * 100) / 100);
  // the books balance: every player's balance is exactly the sum of their ledger rows
  const sums = {};
  for (const r of ctx.ledger) sums[r.playerId] = Math.round(((sums[r.playerId] || 0) + ctx.SIGNED[r.type] * r.amount) * 100) / 100;
  for (const [id, bal] of Object.entries(ctx.wallets)) assert.equal(sums[id], bal, id);
});

test('banning cuts a player off at once and unbanning lets them back', async () => {
  const t = await adminLogin();
  const p = await register(4);
  const sid = await play(p.token, 'demo_slot', [[10, 0]]);
  const ban = (banned) => call(`/admin/api/users/${p.id}/ban`, { method: 'POST', token: t, body: { banned, reason: 'cheating' } });
  assert.equal((await ban('yes')).status, 400);
  assert.equal((await ban(true)).data.banned, true);
  assert.equal((await call('/v1/me', { token: p.token })).status, 401); // token revoked
  assert.equal((await provider('bet', sid, { amount: 1 })).status ?? 'BAD_SESSION', 'BAD_SESSION'); // open game session closed
  const again = await login(4);
  assert.equal(again.status, 403);
  assert.equal(again.data.error, 'banned');
  assert.equal((await call('/admin/api/users/' + p.id, { token: t })).data.banReason, 'cheating');
  assert.equal((await ban(false)).data.banned, false);
  assert.equal((await login(4)).status, 200);
});

test('disabling a game hides it, maintenance mode closes everything, both are reversible', async () => {
  const t = await adminLogin();
  const p = await register(5);
  const ids = async () => (await call('/v1/games', { token: p.token })).data.games?.map((g) => g.id);
  assert.ok((await ids()).includes('demo_cards'));
  assert.equal((await call('/admin/api/games/demo_cards', { method: 'POST', token: t, body: { enabled: false } })).status, 200);
  assert.ok(!(await ids()).includes('demo_cards'));
  assert.equal((await call('/v1/games/launch', { method: 'POST', token: p.token, body: { gameId: 'demo_cards' } })).status, 503);
  assert.equal((await call('/v1/games/launch', { method: 'POST', token: p.token, body: { gameId: 'demo_slot' } })).status, 200);
  assert.equal((await call('/admin/api/games/demo_cards', { method: 'POST', token: t, body: { enabled: 'no' } })).status, 400);
  await call('/admin/api/games/demo_cards', { method: 'POST', token: t, body: { enabled: true } });
  await call('/admin/api/settings', { method: 'POST', token: t, body: { maintenance: true } });
  assert.equal((await call('/v1/games', { token: p.token })).status, 503);
  assert.equal((await call('/v1/games/launch', { method: 'POST', token: p.token, body: { gameId: 'demo_slot' } })).status, 503);
  assert.equal((await login(5)).status, 200); // logging in still works
  await call('/admin/api/settings', { method: 'POST', token: t, body: { maintenance: false } });
  assert.equal((await call('/v1/games', { token: p.token })).status, 200);
  assert.equal((await call('/v1/games', { token: p.token })).data.games[0].enabled, undefined); // the admin flag never reaches the app
});

test('the CSV export neutralises spreadsheet formulas and respects filters', async () => {
  const t = await adminLogin();
  const p = await register(6);
  await call(`/admin/api/users/${p.id}/adjust`, { method: 'POST', token: t, body: { amount: 5, note: '=HYPERLINK("http://evil","x")' } });
  const r = await call(`/admin/api/transactions?format=csv&player=${p.id}&type=adjust`, { token: t });
  assert.equal(r.status, 200);
  const lines = r.data.trim().split('\n');
  assert.equal(lines.length, 2); // header + the one adjust row
  assert.ok(lines[1].includes(`"'=HYPERLINK(""http://evil"",""x"")"`), lines[1]);
  const json = (await call(`/admin/api/transactions?player=${p.id}&size=1&page=1`, { token: t })).data;
  assert.equal(json.size, 1);
  assert.ok(json.total >= 2);
});

test('user search and paging', async () => {
  const t = await adminLogin();
  const all = (await call('/admin/api/users?size=2&page=1', { token: t })).data;
  assert.equal(all.items.length, 2);
  assert.ok(all.total > 2);
  const hit = (await call('/admin/api/users?q=player%206', { token: t })).data;
  assert.equal(hit.total, 1);
  assert.equal(hit.items[0].name, 'Player 6');
});
