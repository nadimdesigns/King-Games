# Game provider layer

How the app opens a third-party (provider) game, and what you still need before it can do so for real.

```
Flutter app ──(player token)──▶ YOUR backend ──(provider key, signed)──▶ Provider
     ▲                              │  ▲                                    │
     │  WebView opens game URL      │  └──── seamless wallet callbacks ─────┘
     └──────────────────────────────┘       (bet / win / rollback, HMAC signed)
```

The app holds **no provider key**. It only knows the URL of your backend and the signed-in player's token.

## In the app (`lib/bw/provider/`)

| File | Role |
| --- | --- |
| `game_provider.dart` | `GameProvider`: `listGames()`, `launch(gameId)`, `balance()` |
| `http_provider.dart` | Talks to your backend (contract below). Maps HTTP errors to `ProviderException` |
| `mock_provider.dart` | Offline stand-in: "launches" the built-in free-to-play game |
| `provider_game_screen.dart` | Loading, error + retry, WebView, close button, host allow-list |
| `provider_hub.dart` | Switch: `--dart-define=GAME_API_URL=...`, session token, allowed hosts, real balance |

Off by default (the app opens the built-in play-coin games). Turn it on at build time:

```
flutter run --dart-define=GAME_API_URL=mock                      # offline mock
flutter run --dart-define=GAME_API_URL=http://10.0.2.2:8787/v1   # local mock backend, Android emulator (debug builds only)
flutter build apk --dart-define=GAME_API_URL=https://api.yourdomain.com/v1
```

Login is wired in (see below): the token from your backend is set for you. To route only some games through the provider set
`GameProviderHub.providerGameIds = {'id1', 'id2'}`; the rest keep opening the built-in versions.

Safety built into the WebView screen: only `https` on the launch host (and subdomains or hosts you add to
`GameProviderHub.extraAllowedHosts`) can load, no http downgrade, no `javascript:` / `file:` / `intent:`, and the launch URL itself must be
http(s). A game leaves via `kinggames://close` or `KingApp.postMessage('close')`.

## Your backend: the contract the app expects

All JSON, `Authorization: Bearer <player token>`.

| Call | Request | Response |
| --- | --- | --- |
| `GET /v1/games` | | `{"games":[{"id","name","category","thumbnail","provider"}]}` |
| `POST /v1/games/launch` | `{"gameId","lang","returnUrl"}` | `{"url","sessionId","expiresAt","orientation"}` |
| `GET /v1/wallet` | | `{"balance":123.45,"currency":"BDT"}` |

Status codes: 401 unauthorized, 402 insufficient funds, 404 unknown game, 503 maintenance.

`/games/launch` is where the backend calls the provider's *launch game* API (signed with the provider key) and relays the game URL.
Launch URLs are short-lived: launch again instead of reusing one.

## Login

When `GAME_API_URL` points at a real backend the login / register form calls it, and the app keeps the session:

| Call | Request | Response |
| --- | --- | --- |
| `POST /v1/auth/login` | `{"phone","password"}` | `{"token","name","id"}`; 401 wrong password, 429 too many tries |
| `POST /v1/auth/register` | `{"name","phone","password","referralCode"?}` | `{"token","name","id","referralCode"}`; 409 phone taken, 400 bad input or unknown code |
| `GET /v1/me` | (Bearer) | `{"name","id","referralCode"}`; 401 token not valid |
| `POST /v1/auth/logout` | (Bearer) | 200 |

- The token is held by `AuthState`, handed to `GameProviderHub.sessionToken` (so every provider call carries it) and saved in
  Android Keystore / iOS Keychain (`flutter_secure_storage`).
- On start the app asks `GET /v1/me` with the saved token and signs in without a password. A rejected token is deleted; a network
  failure keeps it for next time.
- Logout clears the token everywhere and calls `/auth/logout` (best effort).
- Any provider call that gets HTTP 401 signs the player out and the login screen says the session ended.
- Google / Telegram buttons are demo shortcuts; with a real backend they open the phone form (there is no account behind them).
- Without a backend (default, or `GAME_API_URL=mock`) login stays the offline demo: nothing is checked, no token.

Hash passwords on the server (scrypt / argon2 / bcrypt), throttle failed logins and give tokens an expiry. The mock does the first two.

## Referral program and deposits

Every player gets a readable, unique code (`BW` + 6 characters, no 0/O/1/I). The sign-up form has an optional **Referral code** field.

| Call | Request | Response |
| --- | --- | --- |
| `POST /v1/auth/register` | `{..., "referralCode"}` | a friend who registers with a valid code gets the **friend bonus**; unknown code = 400 (the app says the code is not valid), program off = 400 |
| `POST /v1/deposits` | (Bearer) `{"amount","method","clientRef"?}` (100 to 50,000; method `bkash`/`nagad`/`rocket`/`bank`/`demo`) | `201 {"deposit":{...},"referralRewarded":bool}`. `clientRef` makes a retry safe (same key = same row) |
| `GET /v1/referral` | (Bearer) | `{"enabled","code","referrerReward","refereeBonus","minDeposit","joined","deposited","earned","invited":[{"name","joinedAt","status","reward"}]}`; friend names are shortened ("Rahim U."), phone numbers never come down |

Rules (changed by staff, audited): **friend bonus** (default 50 coins) at sign-up, **referrer reward** (default 100 coins) when that friend's
**first** deposit is at least the **minimum** (default ৳100). Paid once per friend, as a `bonus` ledger row. A banned referrer is not paid
(the friend's row shows `blocked`). Switching the program off stops new codes being accepted and stops payouts.

Honest limits: the app's ৳ wallet is a demo and no payment gateway exists, so `deposits` are *reports* from the app (labelled demo in
the admin panel), not money that arrived; rewards are play coins in the backend wallet. Before real money, the deposit must be created by the
payment gateway's confirmed callback (never by the app), and you will want per-device / per-phone abuse checks, a cap per referrer,
and a legal review of paying rewards for deposits in your market.

## Seamless wallet (provider → your backend)

The provider calls your backend for every bet and win; **your** database holds the balance. Rules that matter:

- Verify the signature on the **raw** request body before touching anything.
- Make every call **idempotent by transaction id**: a retry returns the first answer and never changes the balance twice.
- `rollback` returns a bet that could not be completed.
- Reject a bet larger than the balance with a clear status (`INSUFFICIENT_FUNDS`).
- Use a real database with transactions (row lock / atomic update), not memory.

Real providers use their own field names and signing scheme; change the bodies, keep the shape.

## Admin panel

### In-app admin panel (Flutter)

The same panel also lives inside the app (`lib/bw/admin/`). Open it from the small **Staff login** link under the Sign in / Sign up buttons.
It follows the app language (EN / বাংলা toggle on the staff sign-in page and under More). It has Dashboard, Users (search, balance adjustment with a required reason, ban/unban, each player's referral code), Money (**Ledger** with type and player filters, and **Deposits**: every deposit with player, phone, method, amount and the total, filter by method, search by name / phone / id),
**Referral** (the program rules with an **Edit rules** dialog; **Codes**: every player's code with friends joined, friends who deposited and coins earned; **Friends**: who brought whom, status joined / rewarded / blocked, first deposit and reward, filter by status),
Games (on/off), and More (maintenance mode, audit log, sign out). Every adjustment, ban and maintenance change asks for confirmation.

- **With a backend**: it talks to `<origin of GAME_API_URL>/admin/api/*`. Set `--dart-define=GAME_ADMIN_URL=https://host/admin/api` to
  point it somewhere else. The staff token is kept in memory only, is never written to disk, and is dropped on sign-out or when the panel
  is closed. A 401 from the server returns staff to the sign-in screen.
- **Without a backend** (`GAME_API_URL` empty or `mock`): it runs on made-up offline data, labelled `DEMO DATA`, sign in with `admin` / `admin123`.
- Honest warning: the panel is inside the player app, so anyone can open the sign-in screen. The only protection is the staff password
  and the server's checks (separate staff token, throttling, audit log). For a real launch prefer a separate staff app or the web panel
  behind an IP allow-list and two-factor login, and strip the in-app entry from the public build.

`backend_mock` also serves a web admin panel (dark or light; it follows the browser setting at first, and the **Light mode / Dark mode** button in the sidebar or on the sign-in page switches it and is remembered): `http://localhost:8787/admin` (user `admin`, password `admin123`; set `ADMIN_USER` /
`ADMIN_PASS` to change them, and never keep the default anywhere real).

| Page | What it does |
| --- | --- |
| Dashboard | users, online, banned, balances, rounds, staked, paid, operator result, RTP, 7-day chart, per-game table |
| Users | search, open a player: balance, totals, recent activity |
| (user) Adjust balance | add or remove coins; amount and a written reason are required, balance cannot go below zero |
| (user) Ban / unban | a ban signs the player out at once (app tokens and open game sessions are revoked) and blocks login (HTTP 403) |
| Transactions | every bet, win, rollback, adjustment and bonus; filter by type / player / game; CSV export (formula-safe) |
| Deposits | every deposit the app reported (player, phone, method, amount, status) with the total of the filter; search and method filter; CSV export |
| Referrals | rules form (on/off, referrer reward, friend bonus, minimum first deposit); every referral code with friends / deposited / earned; every friend who used a code with status and reward; status filter; CSV export |
| Games | switch a game off: it disappears from the app and cannot be launched |
| Audit log | who did what and when (logins, adjustments, bans, game and maintenance switches) |
| Settings | maintenance mode: the app shows "under maintenance" instead of opening games; logins still work |

How it ties to the app: a banned login returns 403 and the app says the account is suspended; a disabled game or maintenance returns
503 and the app shows its maintenance message.

Built-in safeguards worth keeping in the real thing: separate admin credentials and tokens (a player token never works on `/admin`),
login throttling, a strict content-security-policy (no inline script or style, nothing from other hosts), every server value shown as
text and never as HTML, every state change written to the audit log, and a ledger whose rows add up to each balance
(`node --test backend_mock/server.test.js` checks that).

A real admin also needs a database, roles (support can look, finance can adjust), two-factor login, an IP allow-list and approval for
large adjustments.

## Try it end to end without a provider

```
node backend_mock/server.js          # port 8787, app token "demo-token", admin panel at /admin
node --test backend_mock/server.test.js   # the backend's own tests
```

It serves login (demo user `01700000000` / `demo123`, or register your own), the three app calls plus a stand-in game page that places signed bets through the seamless-wallet endpoints.
Dev placeholders only (`PROVIDER_SECRET`, `APP_TOKEN` can be set by environment); users, tokens and wallets are in memory and vanish on restart.

## What you still need for a real provider

1. A signed agreement / licence with a provider or an aggregator that carries their games, and their staging credentials and docs.
2. A backend that implements the launch call and the wallet callbacks above, with a real database and your payment gateway.
3. The legal side of running real-money games in your country.
