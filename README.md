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
