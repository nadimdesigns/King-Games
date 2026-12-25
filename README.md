# BetWin999: gaming app UI (Flutter)

A UI-only Flutter app for a gaming / casino lobby, in **light and dark mode**. Everything runs on sample data: no backend, no accounts,
**no real payments**. Sign-in accepts any details and Deposit / Withdraw only change an in-memory demo balance.

- Screens: Login / Register, Home (hero banner, live-ticking JACKPOT, category tiles, game grid), Games (filters, search, Fishing section),
  Wallet (balance, deposit / withdraw, history), Profile, plus Promotion and Rewards tabs in the same style.
- Light / dark follows the phone; override it (and the language) from the hamburger menu on Home or the gear on Profile.
- Bangla and English: by default the screens use the language shown in the design (Wallet / Profile in Bangla); Settings can force one language everywhere.
- **Playable free games** (`lib/bw/play/`): tapping a game opens a real, play-money version: slots (Super Ace, Mahjong Ways 2, Fortune Gems, 777 Slots,
  Money Coming, Golden Empire, Mega Ace), European Roulette, Jacks-or-Better Video Poker and a fishing shooter (Dragon Fishing, Fishing World, Fishing Panda).
  Wins pop an animated celebration (rays, confetti, count-up, greeting) with sound and a vibration; the speaker button in the game header mutes it.
  Sounds are small synthesized WAVs in `assets/sfx/` played through a tiny native SoundPool (`MainActivity.kt`), so no plugin is needed.
  **Ace Royale** (the card slot opened from the "Super Ace" tile) is a dedicated card slot (`play/super_ace_*.dart`): 5 reels x 4 rows (1,024 ways), golden cards that turn wild, cascading wins with a ×1 ×2 ×3 ×5 multiplier, scatter coins for free games (×2 ×4 ×6 ×10), Buy Bonus, turbo and autoplay, with a loading/PLAY intro and a COMBO popup. The maths is a pure-Dart engine tuned by simulation to about 95% RTP (`test/super_ace_engine_test.dart`). It is an original implementation of that style of game, not the licensed provider game.
  They use a separate **play-coin** balance (10,000 to start; tap the balance to top up). Coins have no cash value and nothing connects to a real-money
  provider. Payout maths is plain Dart (`slotPayout`, `rouletteMultiplier`, `evaluatePoker`, `fishCatchChance`) and unit-tested in `test/play_games_test.dart`.
- Launch: native splash (`drawable/launch_background.xml`, Android 12 splash theme in `values-v31`) followed by an animated Flutter splash (`screens/splash_screen.dart`).
  The app icon is an adaptive icon (full-bleed art, no white plate) with a legacy fallback in `mipmap-*`. The transparent logo is `assets/bw/logo.png`.
- Artwork (logo, hero banner, jackpot panel, category icons, the 8 game covers, nav icons) is cut from the supplied design and lives in `assets/bw/`.
  Replace those PNGs with higher-resolution exports for crisper results. The 4 games not in the design (Money Coming, Golden Empire, Mega Ace, Fishing Panda)
  use placeholder art drawn in code (`lib/bw/widgets/art.dart`); set `Game.asset` in `lib/bw/data/games.dart` to give them covers.
- Code lives in `lib/bw/` (`theme/palette.dart` holds every colour for both modes). Fonts: Poppins + Hind Siliguri (SIL OFL).
- Run: `flutter pub get && flutter run`. Tests: `flutter test`.

The original ShikkhaLoy school preview is still in the repo (`lib/school_app.dart` and the rest of `lib/`), it is just no longer the entry point.

---

# SchoolZee Flutter (UI preview)

A fresh, **UI-only** Flutter app to judge iOS-level smoothness against the React/Capacitor SchoolZee app.
No database, no network, no accounts: every screen runs on sample data (`lib/data.dart`).

- iOS-style page slide + swipe-back (Cupertino transitions on Android), bouncing scroll, finger-down press feedback + haptics.
- Screens: Home (icon grid), Classes, Students (240 rows + search), Attendance, Notifications, Settings (dark mode, English / বাংলা).
- Run: `flutter pub get && flutter run`. Android APK is built by `.github/workflows/android.yml` (release `flutter-latest`).

## ShikkhaLoy backend (optional)
App name **ShikkhaLoy**, package `com.shikkhaloy`, font Comfortaa. Without a backend the app runs on in-memory sample data.
To use Supabase: run `supabase/shikkhaloy.sql` in the project's SQL editor (creates table `"ShikkhaLoy"` + bucket `shikkhaloy-avatars`), then build with
`--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...` (the CI reads the repo secrets `SUPABASE_URL` / `SUPABASE_ANON_KEY` when set).

## Game provider layer

The app can open third-party games through `GameProvider` (`lib/bw/provider/`): app -> your backend -> provider, with the game shown in a safe WebView. It is off by default; see [docs/game-provider.md](docs/game-provider.md) for the contract, the seamless-wallet rules and `backend_mock/server.js`, a dependency-free mock backend (`node backend_mock/server.js`), which also serves a web **admin panel** at `/admin` (dashboard, users, balance adjustments, bans, transactions, deposits, referral codes and rules, game on/off, maintenance mode, audit log). Login is wired to the same backend (token kept in secure storage, auto-login at start, session-expiry handling). The app opens straight on the lobby as a guest: every game runs in free **DEMO** mode (play coins, never real money, never the game provider), and the bottom bar shows full-width **Sign in / Sign up** buttons instead of the tab bar until the player signs in. The same admin panel is also built into the app (guest bar -> **Staff login**; offline demo data when no backend is set). **Refer & Earn**: every player has a code (Profile > Referral, Promotion, third home banner); the sign-up form takes a friend's code, and the referrer is paid when that friend first deposits; staff see every code, friend, reward and deposit in the admin panel (rules are editable there). Deposits are demo reports until a payment gateway exists. Play coins show a reference rate of 10 coins ≈ ৳1 (`lib/bw/coin_rate.dart`); it is display only, coins have no cash value and nothing converts them. No provider key ever goes into the app.
