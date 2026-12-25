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

// ---------------------------------------------------------------- referrals and deposits
const reg = async (n, extra = {}, name = `Player ${n}`) => call('/v1/auth/register', { method: 'POST', body: { name, phone: `0190000${String(n).padStart(4, '0')}`, password: 'secret1', ...extra } });
const deposit = (token, body) => call('/v1/deposits', { method: 'POST', token, body });
const bal = async (token) => (await call('/v1/wallet', { token })).data.balance;

test('every player gets a unique readable referral code', async () => {
  const a = (await reg(40)).data, b = (await reg(41)).data;
  assert.match(a.referralCode, /^BW[A-HJ-NP-Z2-9]{6}$/);
  assert.notEqual(a.referralCode, b.referralCode);
  assert.equal((await call('/v1/me', { token: a.token })).data.referralCode, a.referralCode);
});

test('a friend who registers with a code gets the bonus; the referrer is paid on the first qualifying deposit, once', async () => {
  const t = await adminLogin();
  const a = (await reg(42)).data;
  const bad = await reg(43, { referralCode: 'BWNOSUCH' });
  assert.equal(bad.status, 400);
  assert.equal((await login(43)).status, 401); // the failed sign-up created nobody
  const f = await reg(43, { referralCode: ` ${a.referralCode.toLowerCase().slice(0, 4)}-${a.referralCode.slice(4)} ` }); // lower case, stray space and dash are tolerated
  assert.equal(f.status, 201);
  assert.equal(await bal(f.data.token), 1050); // 1000 signup + 50 friend bonus
  const mine = () => call('/v1/referral', { token: a.token });
  let r = (await mine()).data;
  assert.equal(r.code, a.referralCode);
  assert.deepEqual([r.joined, r.deposited, r.earned], [1, 0, 0]);
  assert.equal(r.invited[0].name, 'Player 4.'); // first name and the initial of the next word only
  assert.equal(r.invited[0].status, 'joined');
  assert.equal(JSON.stringify(r).includes('0190000'), false); // a friend's phone number is never shown

  assert.equal((await deposit(f.data.token, { amount: 50, method: 'bkash' })).status, 400); // under the minimum
  assert.equal((await deposit(f.data.token, { amount: 500, method: 'cash' })).status, 400); // unknown method
  assert.equal((await deposit(f.data.token, { amount: 1e9, method: 'bkash' })).status, 400);
  assert.equal((await deposit(f.data.token, { amount: 'ten' })).status, 400);
  assert.equal((await deposit('nope', { amount: 500 })).status, 401);
  assert.equal(await bal(a.token), 1000); // nothing paid yet

  const d1 = await deposit(f.data.token, { amount: 500, method: 'bkash', clientRef: 'abc' });
  assert.equal(d1.status, 201);
  assert.equal(d1.data.referralRewarded, true);
  assert.equal(await bal(a.token), 1100);
  const again = await deposit(f.data.token, { amount: 500, method: 'bkash', clientRef: 'abc' }); // the app retried the same request
  assert.equal(again.data.deposit.id, d1.data.deposit.id);
  const d2 = await deposit(f.data.token, { amount: 700, method: 'nagad' });
  assert.equal(d2.data.referralRewarded, false);
  assert.equal(await bal(a.token), 1100); // paid once only

  r = (await mine()).data;
  assert.deepEqual([r.joined, r.deposited, r.earned], [1, 1, 100]);
  assert.equal(r.invited[0].status, 'rewarded');

  const dep = (await call('/admin/api/deposits?q=Player%2043', { token: t })).data;
  assert.equal(dep.total, 2);
  assert.equal(dep.sum, 1200);
  assert.deepEqual(dep.items.map((x) => [x.amount, x.method, x.playerId]), [[700, 'nagad', f.data.id], [500, 'bkash', f.data.id]]);
  assert.equal(dep.items[0].phone, '01900000043'); // staff do see who deposited
  const refs = (await call(`/admin/api/referrals?q=${a.referralCode}`, { token: t })).data;
  assert.equal(refs.total, 1);
  assert.deepEqual([refs.items[0].status, refs.items[0].reward, refs.items[0].bonus, refs.items[0].depositAmount, refs.items[0].referrerId, refs.items[0].refereeId], ['rewarded', 100, 50, 500, a.id, f.data.id]);
  const codes = (await call(`/admin/api/referral-codes?q=${a.referralCode}`, { token: t })).data;
  assert.deepEqual([codes.total, codes.items[0].referred, codes.items[0].rewarded, codes.items[0].earned], [1, 1, 1, 100]);
  assert.equal((await call(`/admin/api/referral-codes?q=${f.data.id}`, { token: t })).data.items[0].referredBy, a.id);
  const led = (await call(`/admin/api/transactions?player=${a.id}&type=bonus`, { token: t })).data.items;
  assert.ok(led.some((x) => x.amount === 100 && x.note.includes('referral reward')));
});

test('a banned referrer is not paid', async () => {
  const t = await adminLogin();
  const a = (await reg(44)).data;
  const f = (await reg(45, { referralCode: a.referralCode })).data;
  await call(`/admin/api/users/${a.id}/ban`, { method: 'POST', token: t, body: { banned: true, reason: 'test' } });
  assert.equal((await deposit(f.token, { amount: 500 })).data.referralRewarded, false);
  const row = (await call(`/admin/api/referrals?q=${a.id}`, { token: t })).data.items[0];
  assert.deepEqual([row.status, row.reward], ['blocked', 0]);
  assert.equal(ctxBalance(a.id), 1000);
});
const ctxBalance = (id) => ctx.wallets[id];

test('staff can change the referral rules; they are validated, audited, and "off" really stops it', async () => {
  const t = await adminLogin();
  const set = (b) => call('/admin/api/referral-settings', { method: 'POST', token: t, body: b });
  const ok = { enabled: true, referrerReward: 250, refereeBonus: 0, minDeposit: 1000 };
  assert.equal((await set({ ...ok, referrerReward: -1 })).status, 400);
  assert.equal((await set({ ...ok, minDeposit: '5' })).status, 400);
  assert.equal((await set({ enabled: 'yes' })).status, 400);
  assert.equal((await set(ok)).status, 200);
  assert.deepEqual((await call('/admin/api/referral-settings', { token: t })).data, ok);

  const a = (await reg(46)).data;
  const f = (await reg(47, { referralCode: a.referralCode })).data;
  assert.equal(await bal(f.token), 1000); // friend bonus is 0 now
  assert.equal((await deposit(f.token, { amount: 500 })).data.referralRewarded, false); // below the new minimum of 1000
  assert.equal((await deposit(f.token, { amount: 1000 })).data.referralRewarded, true);
  assert.equal(await bal(a.token), 1250);

  await set({ ...ok, enabled: false });
  assert.equal((await reg(48, { referralCode: a.referralCode })).status, 400); // program is off
  assert.equal((await reg(49)).status, 201); // signing up without a code still works
  const audit = (await call('/admin/api/audit', { token: t })).data.items;
  assert.ok(audit.some((x) => x.action === 'referral_settings' && x.detail.includes('referrer 250')));
  await set({ enabled: true, referrerReward: 100, refereeBonus: 50, minDeposit: 100 }); // back to the defaults
});

test('deposit and referral lists need staff, paginate, and export safe CSV', async () => {
  const t = await adminLogin();
  const p = (await reg(50, {}, '=HYPERLINK("x")')).data;
  await deposit(p.token, { amount: 300, method: 'rocket' });
  for (const path of ['/admin/api/deposits', '/admin/api/referrals', '/admin/api/referral-codes', '/admin/api/referral-settings']) {
    assert.equal((await call(path)).status, 401, path);
    assert.equal((await call(path, { token: p.token })).status, 401, path);
  }
  const page2 = (await call('/admin/api/deposits?size=1&page=2', { token: t })).data;
  assert.equal(page2.items.length, 1);
  assert.equal((await call('/admin/api/deposits?method=rocket', { token: t })).data.items.every((x) => x.method === 'rocket'), true);
  const csv = (await call('/admin/api/deposits?format=csv&method=rocket', { token: t })).data;
  assert.match(csv, /^id,time,player_id,player,phone,amount,method,status/);
  assert.match(csv, /'=HYPERLINK/); // neutralised
  assert.match((await call('/admin/api/referrals?format=csv', { token: t })).data, /^id,time,code,referrer_id/);
  assert.match((await call('/admin/api/referral-codes?format=csv', { token: t })).data, /^player_id,player,phone,code/);
  const s = (await call('/admin/api/stats', { token: t })).data;
  assert.ok(s.deposits >= 4 && s.depositTotal > 0 && s.referrals >= 3 && s.referralPaid >= 100);
});
