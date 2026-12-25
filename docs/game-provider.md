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

After login set `GameProviderHub.sessionToken = <token from your backend>`. To route only some games through the provider set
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

## Seamless wallet (provider → your backend)

The provider calls your backend for every bet and win; **your** database holds the balance. Rules that matter:

- Verify the signature on the **raw** request body before touching anything.
- Make every call **idempotent by transaction id**: a retry returns the first answer and never changes the balance twice.
- `rollback` returns a bet that could not be completed.
- Reject a bet larger than the balance with a clear status (`INSUFFICIENT_FUNDS`).
- Use a real database with transactions (row lock / atomic update), not memory.

Real providers use their own field names and signing scheme; change the bodies, keep the shape.

## Try it end to end without a provider

```
node backend_mock/server.js          # port 8787, app token "demo-token"
```

It serves the three app calls plus a stand-in game page that places signed bets through the seamless-wallet endpoints.
Dev placeholders only (`PROVIDER_SECRET`, `APP_TOKEN` can be set by environment).

## What you still need for a real provider

1. A signed agreement / licence with a provider or an aggregator that carries their games, and their staging credentials and docs.
2. A backend that implements the launch call and the wallet callbacks above, with a real database and your payment gateway.
3. The legal side of running real-money games in your country.
