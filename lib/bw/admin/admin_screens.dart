import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../i18n.dart';
import '../provider/provider_hub.dart';
import '../theme/palette.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';
import 'admin_api.dart';
import 'admin_models.dart';

/// Staff area. Follows the app language (English / বাংলা); the toggle sits on the staff sign-in page and under More.

/// What every admin screen needs: the API, and how to leave when the server ends the session.
class AdminScope extends InheritedWidget {
  const AdminScope({super.key, required this.api, required this.onExpired, required this.onSignOut, required super.child});
  final AdminApi api;
  final VoidCallback onExpired;
  final VoidCallback onSignOut;

  static AdminScope of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<AdminScope>()!;
  @override
  bool updateShouldNotify(AdminScope old) => api != old.api;
}

String adminMessage(BuildContext c, AdminException e) {
  switch (e.error) {
    case AdminError.unauthorized:
      return c.tr('Your staff session ended. Please sign in again.', 'আপনার স্টাফ সেশন শেষ হয়েছে। আবার সাইন ইন করুন।');
    case AdminError.tooManyAttempts:
      return c.tr('Too many attempts. Wait a minute and try again.', 'অনেকবার চেষ্টা হয়েছে। এক মিনিট অপেক্ষা করে আবার চেষ্টা করুন।');
    case AdminError.network:
      return c.tr('No connection to the server.', 'সার্ভারের সাথে সংযোগ নেই।');
    case AdminError.notFound:
      return e.message.isEmpty ? c.tr('Not found.', 'খুঁজে পাওয়া যায়নি।') : _serverText(c, e.message);
    case AdminError.invalid:
      return e.message.isEmpty ? c.tr('That was not accepted.', 'এটি গ্রহণ করা হয়নি।') : _serverText(c, e.message);
    case AdminError.unknown:
      return c.tr('Something went wrong (${e.message}).', 'কিছু একটা ভুল হয়েছে (${e.message})।');
  }
}

/// The backend answers in English; the messages it is known to send are translated, anything else is shown as received.
String _serverText(BuildContext c, String m) {
  const bn = {
    'balance cannot go below zero': 'ব্যালেন্স শূন্যের নিচে নামতে পারবে না।',
    'amount must be a non-zero number up to 1,000,000': 'অ্যামাউন্ট শূন্য হতে পারবে না এবং ১০,০০,০০০-এর বেশি হবে না।',
    'a note of 3 to 200 characters is required': 'কারণ ৩ থেকে ২০০ অক্ষরের মধ্যে লিখতে হবে।',
    'unknown user': 'প্লেয়ার খুঁজে পাওয়া যায়নি।',
    'unknown game': 'গেম খুঁজে পাওয়া যায়নি।',
  };
  final en = '${m[0].toUpperCase()}${m.substring(1)}.';
  return c.tr(en, bn[m] ?? en);
}

/// Ledger row type, in the reader's language.
String _typeLabel(BuildContext c, String t) {
  switch (t) {
    case 'bet':
      return c.tr('Bet', 'বাজি');
    case 'win':
      return c.tr('Win', 'জয়');
    case 'rollback':
      return c.tr('Rollback', 'ফেরত');
    case 'adjust':
      return c.tr('Adjust', 'অ্যাডজাস্ট');
    case 'bonus':
      return c.tr('Bonus', 'বোনাস');
    default:
      return t.isEmpty ? c.tr('All', 'সব') : '${t[0].toUpperCase()}${t.substring(1)}';
  }
}

String _actionLabel(BuildContext c, String a) {
  const bn = {
    'login': 'লগইন',
    'login_failed': 'লগইন ব্যর্থ',
    'logout': 'লগআউট',
    'adjust_balance': 'ব্যালেন্স অ্যাডজাস্ট',
    'ban_user': 'প্লেয়ার ব্যান',
    'unban_user': 'প্লেয়ার আনব্যান',
    'enable_game': 'গেম চালু',
    'disable_game': 'গেম বন্ধ',
    'maintenance_on': 'মেইনটেন্যান্স চালু',
    'maintenance_off': 'মেইনটেন্যান্স বন্ধ',
  };
  return c.tr(a.replaceAll('_', ' '), bn[a] ?? a.replaceAll('_', ' '));
}

/// English | বাংলা switch for the whole app (same setting as Settings > Language).
class AdminLangToggle extends StatelessWidget {
  const AdminLangToggle({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final bn = LangScope.of(context) == LangMode.bn;
    Widget seg(String text, bool on, LangMode m, String key) => BwTap(
          key: ValueKey(key),
          onTap: () => langMode.value = m,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: on ? p.goldText : Colors.transparent, borderRadius: BorderRadius.circular(99)),
            child: Text(text, style: TextStyle(color: on ? p.surface : p.textDim, fontWeight: FontWeight.w700, fontSize: 12.5)),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(99), border: Border.all(color: p.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [seg('EN', !bn, LangMode.en, 'admin_lang_en'), seg('বাংলা', bn, LangMode.bn, 'admin_lang_bn')]),
    );
  }
}

/// Pushes [page] above the admin root with the same scope.
Future<T?> _push<T>(BuildContext context, Widget page) {
  final s = AdminScope.of(context);
  return Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: (_) => AdminScope(api: s.api, onExpired: s.onExpired, onSignOut: s.onSignOut, child: page)));
}

void _toast(BuildContext c, String m) {
  final s = ScaffoldMessenger.of(c);
  s.hideCurrentSnackBar();
  s.showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));
}

/// Entry point: staff sign-in, then the panel. Uses the backend's staff API when one is configured, otherwise offline demo data.
class AdminEntry extends StatefulWidget {
  const AdminEntry({super.key, this.api});

  /// Tests pass their own.
  final AdminApi? api;

  static Future<void> open(BuildContext context) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(settings: const RouteSettings(name: 'admin_root'), builder: (_) => const AdminEntry()));

  @override
  State<AdminEntry> createState() => _AdminEntryState();
}

class _AdminEntryState extends State<AdminEntry> {
  late final AdminApi _api = widget.api ?? (GameProviderHub.adminBaseUrl.isEmpty ? DemoAdminApi() : HttpAdminApi(baseUrl: GameProviderHub.adminBaseUrl));
  String? _user;
  bool _expiredNote = false;

  void _leaveSubPages() => Navigator.of(context).popUntil((r) => r.isFirst || r.settings.name == 'admin_root' || r.settings.name == '/');

  void _expired() {
    if (_user == null || !mounted) return;
    _leaveSubPages();
    setState(() {
      _user = null;
      _expiredNote = true;
    });
  }

  Future<void> _signOut() async {
    _leaveSubPages();
    await _api.logout();
    if (mounted) setState(() => _user = null);
  }

  @override
  void dispose() {
    _api.logout(); // forget the staff token whenever the panel is left
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdminScope(
      api: _api,
      onExpired: _expired,
      onSignOut: _signOut,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: _user == null ? AdminLoginScreen(key: const ValueKey('admin_login'), expired: _expiredNote, onSignedIn: (u) => setState(() {
              _user = u;
              _expiredNote = false;
            })) : AdminShell(key: const ValueKey('admin_shell'), user: _user!),
      ),
    );
  }
}

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key, required this.onSignedIn, this.expired = false});
  final void Function(String user) onSignedIn;
  final bool expired;
  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _u = TextEditingController();
  final _p = TextEditingController();
  bool _busy = false, _hide = true;
  String? _err;

  @override
  void dispose() {
    _u.dispose();
    _p.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_busy) return;
    if (_u.text.trim().isEmpty || _p.text.isEmpty) return setState(() => _err = context.tr('Enter the staff username and password.', 'স্টাফ ইউজারনেম ও পাসওয়ার্ড দিন।'));
    setState(() {
      _busy = true;
      _err = null;
    });
    final api = AdminScope.of(context).api;
    try {
      final user = await api.login(_u.text.trim(), _p.text);
      if (mounted) widget.onSignedIn(user);
    } on AdminException catch (e) {
      if (mounted) setState(() => _err = e.error == AdminError.unauthorized ? context.tr('Wrong username or password.', 'ইউজারনেম বা পাসওয়ার্ড ভুল।') : adminMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final demo = AdminScope.of(context).api.isDemo;
    InputDecoration deco(String hint, IconData icon, {Widget? suffix}) => InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, color: p.textDim),
          suffixIcon: suffix,
          filled: true,
          fillColor: p.surfaceAlt,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.border)),
        );
    return Scaffold(
      body: BwBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
            Row(children: [IconButton(key: const ValueKey('admin_back'), onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back_rounded, color: p.text)), const Spacer(), const AdminLangToggle()]),
            const SizedBox(height: 18),
            Icon(Icons.admin_panel_settings_rounded, size: 64, color: p.goldText),
            const SizedBox(height: 10),
            Text(context.tr('Staff sign in', 'স্টাফ সাইন ইন'), textAlign: TextAlign.center, style: TextStyle(color: p.text, fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(context.tr('Admin panel for KING GAMES staff', 'KING GAMES স্টাফদের অ্যাডমিন প্যানেল'), textAlign: TextAlign.center, style: TextStyle(color: p.textDim, fontSize: 13.5)),
            if (widget.expired) ...[
              const SizedBox(height: 14),
              Text(context.tr('Your staff session ended. Please sign in again.', 'আপনার স্টাফ সেশন শেষ হয়েছে। আবার সাইন ইন করুন।'), key: const ValueKey('admin_notice'), textAlign: TextAlign.center, style: TextStyle(color: p.danger, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 26),
            TextField(key: const ValueKey('admin_user'), controller: _u, autocorrect: false, textInputAction: TextInputAction.next, style: TextStyle(color: p.text), decoration: deco(context.tr('Username', 'ইউজারনেম'), Icons.person_rounded)),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('admin_pass'),
              controller: _p,
              obscureText: _hide,
              onSubmitted: (_) => _go(),
              style: TextStyle(color: p.text),
              decoration: deco(context.tr('Password', 'পাসওয়ার্ড'), Icons.lock_rounded, suffix: IconButton(icon: Icon(_hide ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: p.textDim), onPressed: () => setState(() => _hide = !_hide))),
            ),
            if (_err != null) ...[
              const SizedBox(height: 10),
              Text(_err!, key: const ValueKey('admin_error'), style: TextStyle(color: p.danger, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 18),
            GradientButton(key: const ValueKey('admin_submit'), label: _busy ? '…' : context.tr('Sign in', 'সাইন ইন'), onTap: _busy ? null : _go),
            if (demo) ...[
              const SizedBox(height: 22),
              BwCard(
                child: Text(context.tr('DEMO MODE: no backend is configured, so this panel shows made-up players. Sign in with admin / admin123.', 'ডেমো মোড: কোনো ব্যাকএন্ড সেট করা নেই, তাই এখানে বানানো প্লেয়ার দেখাচ্ছে। admin / admin123 দিয়ে সাইন ইন করুন।'), key: const ValueKey('admin_demo_hint'), style: TextStyle(color: p.textDim, fontSize: 12.5, height: 1.4)),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- shell

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.user});
  final String user;
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tab = 0;

  /// Bumped when a tab is opened again, so its page is rebuilt and reloads fresh data.
  final List<int> _gen = List.filled(5, 0);

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final pages = <Widget>[
      _DashboardTab(key: ValueKey('t0_${_gen[0]}')),
      _UsersTab(key: ValueKey('t1_${_gen[1]}')),
      _MoneyTab(key: ValueKey('t2_${_gen[2]}')),
      _GamesTab(key: ValueKey('t3_${_gen[3]}')),
      _MoreTab(key: ValueKey('t4_${_gen[4]}'), user: widget.user),
    ];
    return Scaffold(
      body: BwBackground(child: SafeArea(bottom: false, child: IndexedStack(index: _tab, children: pages))),
      bottomNavigationBar: NavigationBar(
        key: const ValueKey('admin_nav'),
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() {
          if (i != _tab) _gen[i]++;
          _tab = i;
        }),
        backgroundColor: p.navBg,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.dashboard_rounded), label: context.tr('Dashboard', 'ড্যাশবোর্ড')),
          NavigationDestination(icon: const Icon(Icons.people_alt_rounded), label: context.tr('Users', 'প্লেয়ার')),
          NavigationDestination(icon: const Icon(Icons.receipt_long_rounded), label: context.tr('Money', 'লেনদেন')),
          NavigationDestination(icon: const Icon(Icons.sports_esports_rounded), label: context.tr('Games', 'গেম')),
          NavigationDestination(icon: const Icon(Icons.tune_rounded), label: context.tr('More', 'আরও')),
        ],
      ),
    );
  }
}

/// Loads something, shows spinner / error with Retry, supports pull to refresh, and ends the session on HTTP 401.
class AdminLoader<T> extends StatefulWidget {
  const AdminLoader({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  @override
  State<AdminLoader<T>> createState() => _AdminLoaderState<T>();
}

class _AdminLoaderState<T> extends State<AdminLoader<T>> {
  late Future<T> _f = widget.load();

  Future<void> _reload() {
    final f = widget.load();
    setState(() {
      _f = f;
    });
    return f.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return FutureBuilder<T>(
      future: _f,
      builder: (context, snap) {
        if (snap.hasError) {
          final e = snap.error;
          if (e is AdminException && e.error == AdminError.unauthorized) {
            WidgetsBinding.instance.addPostFrameCallback((_) => AdminScope.of(context).onExpired());
            return const SizedBox.shrink();
          }
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.cloud_off_rounded, color: p.textDim, size: 48),
                const SizedBox(height: 12),
                Text(e is AdminException ? adminMessage(context, e) : context.tr('Could not load.', 'লোড করা যায়নি।'), key: const ValueKey('admin_load_error'), textAlign: TextAlign.center, style: TextStyle(color: p.text)),
                const SizedBox(height: 14),
                FilledButton(key: const ValueKey('admin_retry'), onPressed: _reload, child: Text(context.tr('Try again', 'আবার চেষ্টা করুন'))),
              ]),
            ),
          );
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return RefreshIndicator(onRefresh: _reload, child: widget.builder(context, snap.data as T, _reload));
      },
    );
  }
}

Widget _title(BuildContext context, String text, {Widget? trailing}) {
  final p = context.bw;
  final demo = AdminScope.of(context).api.isDemo;
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
    child: Row(children: [
      Expanded(child: Text(text, style: TextStyle(color: p.text, fontSize: 24, fontWeight: FontWeight.w800))),
      if (demo) Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: p.goldText)), child: Text(context.tr('DEMO DATA', 'ডেমো ডেটা'), style: TextStyle(color: p.goldText, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: .6))),
      ?trailing,
    ]),
  );
}

// ---------------------------------------------------------------- dashboard

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({super.key});
  @override
  Widget build(BuildContext context) {
    final api = AdminScope.of(context).api;
    final p = context.bw;
    return AdminLoader<AdminStats>(
      load: api.stats,
      builder: (context, s, reload) {
        Widget card(String k, String v, {Color? color, String? key}) => SizedBox(
              width: (MediaQuery.sizeOf(context).width - 16 * 2 - 10) / 2,
              child: BwCard(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(k.toUpperCase(), style: TextStyle(color: p.textDim, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .6)),
                  const SizedBox(height: 4),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(v, key: key == null ? null : ValueKey(key), style: TextStyle(color: color ?? p.text, fontSize: 22, fontWeight: FontWeight.w800))),
                ]),
              ),
            );
        return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
          _title(context, context.tr('Dashboard', 'ড্যাশবোর্ড')),
          if (s.maintenance)
            Container(
              key: const ValueKey('admin_maint_banner'),
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: p.gold.withValues(alpha: .15), border: Border.all(color: p.gold), borderRadius: BorderRadius.circular(12)),
              child: Text(context.tr('Maintenance mode is ON: players cannot open any game.', 'মেইনটেন্যান্স মোড চালু: প্লেয়াররা কোনো গেম খুলতে পারবে না।'), style: TextStyle(color: p.goldText, fontWeight: FontWeight.w600)),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 10, runSpacing: 10, children: [
              card(context.tr('Users', 'প্লেয়ার'), groupInt(s.users), key: 'stat_users'),
              card(context.tr('Online now', 'এখন অনলাইনে'), groupInt(s.online)),
              card(context.tr('Banned', 'ব্যান'), groupInt(s.banned), color: s.banned > 0 ? p.danger : null),
              card(context.tr('Player balances', 'প্লেয়ারদের ব্যালেন্স'), money(s.totalBalance, decimals: 0)),
              card(context.tr('Rounds', 'রাউন্ড'), groupInt(s.rounds)),
              card(context.tr('Staked', 'মোট বাজি'), money(s.staked, decimals: 0), key: 'stat_staked'),
              card(context.tr('Paid out', 'মোট পেআউট'), money(s.paid, decimals: 0)),
              card(context.tr('Operator result', 'অপারেটরের ফল'), money(s.ggr, decimals: 0), color: s.ggr >= 0 ? p.success : p.danger, key: 'stat_ggr'),
              card('RTP', s.rtp == null ? '–' : '${s.rtp!.toStringAsFixed(1)}%'),
            ]),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: BwCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr('Last 7 days', 'গত ৭ দিন'), style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                SizedBox(height: 150, width: double.infinity, child: CustomPaint(key: const ValueKey('admin_chart'), painter: _DayBars(s.days, staked: p.success, paid: p.goldText, label: p.textDim))),
                const SizedBox(height: 8),
                Row(children: [_dot(p.success), const SizedBox(width: 6), Text(context.tr('Staked', 'বাজি'), style: TextStyle(color: p.textDim, fontSize: 12)), const SizedBox(width: 16), _dot(p.goldText), const SizedBox(width: 6), Text(context.tr('Paid out', 'পেআউট'), style: TextStyle(color: p.textDim, fontSize: 12))]),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: BwCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr('By game', 'গেম অনুযায়ী'), style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (s.byGame.isEmpty) Text(context.tr('No rounds yet.', 'এখনও কোনো রাউন্ড হয়নি।'), style: TextStyle(color: p.textDim)),
                for (final g in s.byGame)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(child: Text(g.name, style: TextStyle(color: p.text, fontWeight: FontWeight.w600))),
                      Text(context.tr('${groupInt(g.rounds)} rounds', '${groupInt(g.rounds)} রাউন্ড'), style: TextStyle(color: p.textDim, fontSize: 12.5)),
                      const SizedBox(width: 12),
                      Text('${money(g.staked, decimals: 0)} / ${money(g.paid, decimals: 0)}', style: TextStyle(color: p.text, fontSize: 13)),
                    ]),
                  ),
              ]),
            ),
          ),
        ]);
      },
    );
  }

  Widget _dot(Color c) => Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)));
}

class _DayBars extends CustomPainter {
  _DayBars(this.days, {required this.staked, required this.paid, required this.label});
  final List<DayStat> days;
  final Color staked, paid, label;

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) return;
    final maxV = days.fold<double>(1, (m, d) => d.staked > m ? d.staked : (d.paid > m ? d.paid : m));
    const labelH = 18.0;
    final plotH = size.height - labelH;
    final slot = size.width / days.length;
    for (var i = 0; i < days.length; i++) {
      final d = days[i];
      final x = i * slot;
      for (final (j, v, c) in [(0, d.staked, staked), (1, d.paid, paid)]) {
        final h = plotH * v / maxV;
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(x + slot * (.14 + j * .36), plotH - h, slot * .32, h), const Radius.circular(3));
        canvas.drawRRect(r, Paint()..color = c);
      }
      final tp = TextPainter(text: TextSpan(text: d.day.length >= 10 ? d.day.substring(5) : d.day, style: TextStyle(color: label, fontSize: 10)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(x + (slot - tp.width) / 2, plotH + 4));
    }
  }

  @override
  bool shouldRepaint(covariant _DayBars old) => old.days != days;
}

// ---------------------------------------------------------------- users

class _UsersTab extends StatefulWidget {
  const _UsersTab({super.key});
  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  final _search = TextEditingController();
  Timer? _debounce;
  final List<AdminUser> _items = [];
  int _total = 0, _page = 0;
  bool _loading = false, _loaded = false;
  AdminException? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(reset: true));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    final api = AdminScope.of(context).api;
    final scope = AdminScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _items.clear();
        _page = 0;
      }
    });
    try {
      final r = await api.users(q: _search.text.trim(), page: _page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(r.items);
        _total = r.total;
        _page = r.page;
        _loaded = true;
      });
    } on AdminException catch (e) {
      if (!mounted) return;
      if (e.error == AdminError.unauthorized) return scope.onExpired();
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Column(children: [
      _title(context, context.tr('Users', 'প্লেয়ার')),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: TextField(
          key: const ValueKey('admin_search'),
          controller: _search,
          style: TextStyle(color: p.text),
          onChanged: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 300), () => _load(reset: true));
          },
          decoration: InputDecoration(hintText: context.tr('Search name, phone or id', 'নাম, ফোন বা আইডি দিয়ে খুঁজুন'), prefixIcon: Icon(Icons.search_rounded, color: p.textDim), filled: true, fillColor: p.surfaceAlt, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.border))),
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
            if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(adminMessage(context, _error!), key: const ValueKey('admin_users_error'), style: TextStyle(color: p.danger))),
            if (_loaded && _items.isEmpty && !_loading) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(context.tr('No players found.', 'কোনো প্লেয়ার পাওয়া যায়নি।'), style: TextStyle(color: p.textDim)))),
            for (final u in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: BwTap(
                  key: ValueKey('user_${u.id}'),
                  onTap: () async {
                    await _push<void>(context, UserDetailScreen(userId: u.id));
                    if (mounted) _load(reset: true);
                  },
                  child: BwCard(
                    padding: const EdgeInsets.all(12),
                    radius: 16,
                    child: Row(children: [
                      CircleAvatar(backgroundColor: p.surfaceAlt, child: Text(u.name.isEmpty ? '?' : u.name[0].toUpperCase(), style: TextStyle(color: p.text, fontWeight: FontWeight.w800))),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 15)),
                        Text('${u.phone}  ·  ${u.id}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textDim, fontSize: 12)),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(money(u.balance), style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                        _Pill(u.banned ? context.tr('Banned', 'ব্যান') : context.tr('Active', 'সক্রিয়'), ok: !u.banned),
                      ]),
                    ]),
                  ),
                ),
              ),
            if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            if (!_loading && _items.length < _total) Center(child: TextButton(key: const ValueKey('admin_users_more'), onPressed: _load, child: Text(context.tr('Load more (${_items.length} of $_total)', 'আরও দেখুন (${_items.length} / $_total)')))),
          ]),
        ),
      ),
    ]);
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {required this.ok});
  final String text;
  final bool ok;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final c = ok ? p.success : p.danger;
    return Container(margin: const EdgeInsets.only(top: 3), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1), decoration: BoxDecoration(border: Border.all(color: c.withValues(alpha: .6)), borderRadius: BorderRadius.circular(99)), child: Text(text, style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700)));
  }
}

class UserDetailScreen extends StatelessWidget {
  const UserDetailScreen({super.key, required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context) {
    final api = AdminScope.of(context).api;
    return Scaffold(
      body: BwBackground(
        child: SafeArea(
          child: AdminLoader<AdminUserDetail>(load: () => api.user(userId), builder: (context, d, reload) => _UserBody(detail: d, reload: reload)),
        ),
      ),
    );
  }
}

class _UserBody extends StatefulWidget {
  const _UserBody({required this.detail, required this.reload});
  final AdminUserDetail detail;
  final Future<void> Function() reload;
  @override
  State<_UserBody> createState() => _UserBodyState();
}

class _UserBodyState extends State<_UserBody> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<bool> _confirm(String title, String body, String yes, {bool danger = false}) async {
    final p = context.bw;
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(key: const ValueKey('admin_confirm_no'), onPressed: () => Navigator.pop(c, false), child: Text(c.tr('Cancel', 'বাতিল'))),
          TextButton(key: const ValueKey('admin_confirm_yes'), onPressed: () => Navigator.pop(c, true), child: Text(yes, style: TextStyle(color: danger ? p.danger : null, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _run(Future<void> Function() f, String done) async {
    final scope = AdminScope.of(context);
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await f();
      if (!mounted) return;
      _amount.clear();
      _note.clear();
      _reason.clear();
      _toast(context, done);
      await widget.reload();
    } on AdminException catch (e) {
      if (!mounted) return;
      if (e.error == AdminError.unauthorized) return scope.onExpired();
      setState(() => _err = adminMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _adjust() async {
    final u = widget.detail.user;
    final a = double.tryParse(_amount.text.trim());
    final note = _note.text.trim();
    if (a == null || a == 0 || a.abs() > 1000000) return setState(() => _err = context.tr('Enter a non-zero amount up to 1,000,000 (use a minus sign to remove coins).', 'শূন্য নয় এমন অ্যামাউন্ট দিন, সর্বোচ্চ ১০,০০,০০০ (কয়েন কমাতে মাইনাস চিহ্ন দিন)।'));
    if (note.length < 3) return setState(() => _err = context.tr('Write a reason of at least 3 characters.', 'কমপক্ষে ৩ অক্ষরের কারণ লিখুন।'));
    final add = a > 0;
    if (!await _confirm(
        add ? context.tr('Add coins?', 'কয়েন যোগ করবেন?') : context.tr('Remove coins?', 'কয়েন কাটবেন?'),
        add ? context.tr('Add ${money(a.abs())} to ${u.name}?\n\nReason: $note', '${u.name}-এর অ্যাকাউন্টে ${money(a.abs())} যোগ করবেন?\n\nকারণ: $note') : context.tr('Remove ${money(a.abs())} from ${u.name}?\n\nReason: $note', '${u.name}-এর অ্যাকাউন্ট থেকে ${money(a.abs())} কাটবেন?\n\nকারণ: $note'),
        add ? context.tr('Add', 'যোগ করুন') : context.tr('Remove', 'কাটুন'),
        danger: !add)) {
      return;
    }
    if (!mounted) return;
    final api = AdminScope.of(context).api;
    await _run(() => api.adjust(u.id, a, note), context.tr('Balance updated', 'ব্যালেন্স আপডেট হয়েছে'));
  }

  Future<void> _ban() async {
    final u = widget.detail.user;
    final ban = !u.banned;
    if (!await _confirm(
        ban ? context.tr('Ban ${u.name}?', '${u.name}-কে ব্যান করবেন?') : context.tr('Unban ${u.name}?', '${u.name}-কে আনব্যান করবেন?'),
        ban ? context.tr('They will be signed out at once and cannot log in until you unban them.', 'সাথে সাথে সাইন আউট হয়ে যাবে এবং আনব্যান না করা পর্যন্ত লগইন করতে পারবে না।') : context.tr('They will be able to log in again.', 'আবার লগইন করতে পারবে।'),
        ban ? context.tr('Ban', 'ব্যান') : context.tr('Unban', 'আনব্যান'),
        danger: ban)) {
      return;
    }
    if (!mounted) return;
    final api = AdminScope.of(context).api;
    await _run(() => api.setBan(u.id, ban, reason: _reason.text.trim()), ban ? context.tr('Player banned', 'প্লেয়ার ব্যান হয়েছে') : context.tr('Player unbanned', 'প্লেয়ার আনব্যান হয়েছে'));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final d = widget.detail, u = d.user;
    Widget kv(String k, String v) => SizedBox(
          width: (MediaQuery.sizeOf(context).width - 32 - 10) / 2,
          child: DecoratedBox(
            decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(12)),
            child: Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k, style: TextStyle(color: p.textDim, fontSize: 11.5)), Text(v, style: TextStyle(color: p.text, fontWeight: FontWeight.w700))])),
          ),
        );
    InputDecoration deco(String hint) => InputDecoration(hintText: hint, filled: true, fillColor: p.surfaceAlt, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.border)));
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
      Row(children: [
        IconButton(key: const ValueKey('admin_user_back'), onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back_rounded, color: p.text)),
        Expanded(child: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 22, fontWeight: FontWeight.w800))),
        _Pill(u.banned ? context.tr('Banned', 'ব্যান') : context.tr('Active', 'সক্রিয়'), ok: !u.banned),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 10, runSpacing: 10, children: [
        kv(context.tr('ID', 'আইডি'), u.id),
        kv(context.tr('Phone', 'ফোন'), u.phone),
        kv(context.tr('Balance', 'ব্যালেন্স'), money(u.balance)),
        kv(context.tr('Staked / paid', 'বাজি / পেআউট'), '${money(d.staked, decimals: 0)} / ${money(d.paid, decimals: 0)}'),
        kv(context.tr('Joined', 'যোগ দিয়েছে'), u.createdAt == null ? '–' : stamp(u.createdAt!)),
        kv(context.tr('Last login', 'শেষ লগইন'), u.lastLogin == null ? '–' : stamp(u.lastLogin!)),
        if (u.banned && u.banReason.isNotEmpty) kv(context.tr('Ban reason', 'ব্যানের কারণ'), u.banReason),
      ]),
      const SizedBox(height: 14),
      BwCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('Adjust balance', 'ব্যালেন্স অ্যাডজাস্ট'), style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          TextField(key: const ValueKey('admin_amount'), controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))], style: TextStyle(color: p.text), decoration: deco(context.tr('Amount: 500 adds, -200 removes', 'অ্যামাউন্ট: 500 দিলে যোগ, -200 দিলে কাটা'))),
          const SizedBox(height: 8),
          TextField(key: const ValueKey('admin_note'), controller: _note, maxLength: 200, style: TextStyle(color: p.text), decoration: deco(context.tr('Reason (required)', 'কারণ (আবশ্যক)')).copyWith(counterText: '')),
          const SizedBox(height: 10),
          GradientButton(key: const ValueKey('admin_apply'), label: context.tr('Apply', 'প্রয়োগ করুন'), height: 46, fontSize: 15, onTap: _busy ? null : _adjust),
        ]),
      ),
      const SizedBox(height: 12),
      BwCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(u.banned ? context.tr('Unban player', 'প্লেয়ার আনব্যান') : context.tr('Ban player', 'প্লেয়ার ব্যান'), style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w700)),
          if (!u.banned) ...[const SizedBox(height: 10), TextField(key: const ValueKey('admin_reason'), controller: _reason, maxLength: 200, style: TextStyle(color: p.text), decoration: deco(context.tr('Reason (optional)', 'কারণ (ঐচ্ছিক)')).copyWith(counterText: ''))],
          const SizedBox(height: 10),
          GradientButton(key: const ValueKey('admin_ban'), label: u.banned ? context.tr('Unban', 'আনব্যান করুন') : context.tr('Ban and sign out', 'ব্যান ও সাইন আউট'), height: 46, fontSize: 15, colors: u.banned ? null : const [Color(0xFFFF6B6B), Color(0xFFC81E3A)], onTap: _busy ? null : _ban),
        ]),
      ),
      if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_err!, key: const ValueKey('admin_action_error'), style: TextStyle(color: p.danger, fontWeight: FontWeight.w600))),
      const SizedBox(height: 18),
      Text(context.tr('Recent activity', 'সাম্প্রতিক কার্যকলাপ'), style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (d.recent.isEmpty) Text(context.tr('Nothing yet.', 'এখনও কিছু নেই।'), style: TextStyle(color: p.textDim)),
      for (final r in d.recent) _LedgerTile(r, showPlayer: false),
    ]);
  }
}

class _LedgerTile extends StatelessWidget {
  const _LedgerTile(this.r, {required this.showPlayer});
  final LedgerRow r;
  final bool showPlayer;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final v = r.signed;
    final icon = {'bet': Icons.casino_rounded, 'win': Icons.emoji_events_rounded, 'rollback': Icons.undo_rounded, 'adjust': Icons.edit_rounded, 'bonus': Icons.card_giftcard_rounded}[r.type] ?? Icons.swap_horiz_rounded;
    final detail = [if (showPlayer) r.playerId, if (r.gameId.isNotEmpty) r.gameId, if (r.note.isNotEmpty && r.type != 'bet' && r.type != 'win') r.note].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: BwCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        radius: 14,
        child: Row(children: [
          Icon(icon, color: p.textDim, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${_typeLabel(context, r.type)}${detail.isEmpty ? '' : '  ·  $detail'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 13.5)),
            Text(stamp(r.at), style: TextStyle(color: p.textDim, fontSize: 11.5)),
          ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${v > 0 ? '+' : ''}${money(v)}', style: TextStyle(color: v > 0 ? p.success : (v < 0 ? p.danger : p.text), fontWeight: FontWeight.w800, fontSize: 14)),
            Text(context.tr('bal ${money(r.balanceAfter)}', 'ব্যাল. ${money(r.balanceAfter)}'), style: TextStyle(color: p.textDim, fontSize: 11)),
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- money (ledger)

class _MoneyTab extends StatefulWidget {
  const _MoneyTab({super.key});
  @override
  State<_MoneyTab> createState() => _MoneyTabState();
}

class _MoneyTabState extends State<_MoneyTab> {
  static const types = ['', 'bet', 'win', 'rollback', 'adjust', 'bonus'];
  final _player = TextEditingController();
  String _type = '';
  final List<LedgerRow> _items = [];
  int _total = 0, _page = 0;
  bool _loading = false, _loaded = false;
  AdminException? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(reset: true));
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    final scope = AdminScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _items.clear();
        _page = 0;
      }
    });
    try {
      final r = await scope.api.transactions(type: _type, player: _player.text.trim(), page: _page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(r.items);
        _total = r.total;
        _page = r.page;
        _loaded = true;
      });
    } on AdminException catch (e) {
      if (!mounted) return;
      if (e.error == AdminError.unauthorized) return scope.onExpired();
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Column(children: [
      _title(context, context.tr('Money', 'লেনদেন')),
      SizedBox(
        height: 42,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (final t in types)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  key: ValueKey('type_${t.isEmpty ? 'all' : t}'),
                  label: Text(_typeLabel(context, t)),
                  selected: _type == t,
                  onSelected: (_) {
                    _type = t;
                    _load(reset: true);
                  },
                ),
              ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        child: TextField(
          key: const ValueKey('admin_player_filter'),
          controller: _player,
          style: TextStyle(color: p.text),
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _load(reset: true),
          decoration: InputDecoration(hintText: context.tr('Filter by player id, e.g. player-1', 'প্লেয়ার আইডি দিয়ে ফিল্টার, যেমন player-1'), prefixIcon: Icon(Icons.filter_alt_rounded, color: p.textDim), filled: true, fillColor: p.surfaceAlt, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.border))),
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(adminMessage(context, _error!), style: TextStyle(color: p.danger))),
            if (_loaded && _items.isEmpty && !_loading) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(context.tr('No transactions.', 'কোনো লেনদেন নেই।'), style: TextStyle(color: p.textDim)))),
            for (final r in _items) _LedgerTile(r, showPlayer: true),
            if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            if (!_loading && _items.length < _total) Center(child: TextButton(key: const ValueKey('admin_money_more'), onPressed: _load, child: Text(context.tr('Load more (${_items.length} of $_total)', 'আরও দেখুন (${_items.length} / $_total)')))),
          ]),
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- games

class _GamesTab extends StatelessWidget {
  const _GamesTab({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = AdminScope.of(context);
    final p = context.bw;
    return AdminLoader<List<AdminGame>>(
      load: scope.api.games,
      builder: (context, games, reload) => ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        _title(context, context.tr('Games', 'গেম')),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text(context.tr('A game that is switched off disappears from the app and cannot be launched.', 'বন্ধ করা গেম অ্যাপ থেকে সরে যায় এবং খোলা যায় না।'), style: TextStyle(color: p.textDim, fontSize: 13))),
        for (final g in games)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: BwCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              radius: 16,
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(g.name, style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 15)),
                  Text('${g.id} · ${g.category} · ${g.provider}', style: TextStyle(color: p.textDim, fontSize: 12)),
                ])),
                Switch(
                  key: ValueKey('game_${g.id}'),
                  value: g.enabled,
                  onChanged: (v) async {
                    try {
                      await scope.api.setGameEnabled(g.id, v);
                      if (context.mounted) _toast(context, v ? context.tr('${g.name} is on', '${g.name} চালু হয়েছে') : context.tr('${g.name} is off', '${g.name} বন্ধ হয়েছে'));
                    } on AdminException catch (e) {
                      if (!context.mounted) return;
                      if (e.error == AdminError.unauthorized) return scope.onExpired();
                      _toast(context, adminMessage(context, e));
                    }
                    await reload();
                  },
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- more: maintenance, audit, sign out

class _MoreTab extends StatelessWidget {
  const _MoreTab({super.key, required this.user});
  final String user;

  @override
  Widget build(BuildContext context) {
    final scope = AdminScope.of(context);
    final p = context.bw;
    return AdminLoader<bool>(
      load: scope.api.maintenance,
      builder: (context, maint, reload) => ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        _title(context, context.tr('More', 'আরও')),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: BwCard(child: Row(children: [Icon(Icons.translate_rounded, color: p.textDim), const SizedBox(width: 12), Expanded(child: Text(context.tr('Language', 'ভাষা'), style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 16))), const AdminLangToggle()])),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: BwCard(
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr('Maintenance mode', 'মেইনটেন্যান্স মোড'), style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 3),
                Text(context.tr('When on, the app shows "under maintenance" instead of opening games. Logins keep working.', 'চালু থাকলে গেম না খুলে অ্যাপ "মেইনটেন্যান্স চলছে" দেখায়। লগইন চলতে থাকে।'), style: TextStyle(color: p.textDim, fontSize: 12.5, height: 1.35)),
              ])),
              Switch(
                key: const ValueKey('admin_maint_switch'),
                value: maint,
                onChanged: (v) async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text(v ? c.tr('Turn maintenance ON?', 'মেইনটেন্যান্স চালু করবেন?') : c.tr('Turn maintenance OFF?', 'মেইনটেন্যান্স বন্ধ করবেন?')),
                      content: Text(v ? c.tr('Every player will be unable to open games until you switch it off.', 'আপনি বন্ধ না করা পর্যন্ত কোনো প্লেয়ার গেম খুলতে পারবে না।') : c.tr('Players will be able to open games again.', 'প্লেয়াররা আবার গেম খুলতে পারবে।')),
                      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text(c.tr('Cancel', 'বাতিল'))), TextButton(key: const ValueKey('admin_confirm_yes'), onPressed: () => Navigator.pop(c, true), child: Text(c.tr('Confirm', 'নিশ্চিত করুন')))],
                    ),
                  );
                  if (ok != true) return;
                  try {
                    await scope.api.setMaintenance(v);
                  } on AdminException catch (e) {
                    if (!context.mounted) return;
                    if (e.error == AdminError.unauthorized) return scope.onExpired();
                    _toast(context, adminMessage(context, e));
                  }
                  await reload();
                },
              ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: BwTap(
            key: const ValueKey('admin_audit_open'),
            onTap: () => _push<void>(context, const AuditScreen()),
            child: BwCard(child: Row(children: [Icon(Icons.history_rounded, color: p.textDim), const SizedBox(width: 12), Expanded(child: Text(context.tr('Audit log', 'অডিট লগ'), style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 16))), Icon(Icons.chevron_right_rounded, color: p.textDim)])),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: BwTap(
            key: const ValueKey('admin_signout'),
            onTap: scope.onSignOut,
            child: BwCard(child: Row(children: [Icon(Icons.logout_rounded, color: p.danger), const SizedBox(width: 12), Expanded(child: Text(context.tr('Sign out ($user)', 'সাইন আউট ($user)'), style: TextStyle(color: p.danger, fontWeight: FontWeight.w700, fontSize: 16)))])),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(scope.api.isDemo ? context.tr('Offline demo: nothing here touches a server.', 'অফলাইন ডেমো: এখানকার কিছুই সার্ভারে যায় না।') : context.tr('Connected to the staff API. The staff session is kept in memory only.', 'স্টাফ API-র সাথে যুক্ত। স্টাফ সেশন শুধু মেমরিতে থাকে।'), textAlign: TextAlign.center, style: TextStyle(color: p.textDim, fontSize: 12)),
        ),
      ]),
    );
  }
}

class AuditScreen extends StatefulWidget {
  const AuditScreen({super.key});
  @override
  State<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<AuditScreen> {
  final List<AuditRow> _items = [];
  int _total = 0, _page = 0;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (_loading) return;
    final scope = AdminScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await scope.api.audit(page: _page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(r.items);
        _total = r.total;
        _page = r.page;
      });
    } on AdminException catch (e) {
      if (!mounted) return;
      if (e.error == AdminError.unauthorized) return scope.onExpired();
      setState(() => _error = adminMessage(context, e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Scaffold(
      body: BwBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            BwPageHeader(title: context.tr('Audit log', 'অডিট লগ'), onBack: () => Navigator.of(context).maybePop()),
            const SizedBox(height: 6),
            if (_error != null) Text(_error!, style: TextStyle(color: p.danger)),
            if (!_loading && _items.isEmpty && _error == null) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(context.tr('Nothing logged yet.', 'এখনও কিছু লগ হয়নি।'), style: TextStyle(color: p.textDim)))),
            for (final a in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: BwCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  radius: 14,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: Text(_actionLabel(context, a.action), style: TextStyle(color: p.text, fontWeight: FontWeight.w700))), Text(a.admin, style: TextStyle(color: p.goldText, fontSize: 12, fontWeight: FontWeight.w700))]),
                    if (a.detail.isNotEmpty) Text(a.detail, style: TextStyle(color: p.textDim, fontSize: 12.5)),
                    Text(stamp(a.at), style: TextStyle(color: p.textDim, fontSize: 11)),
                  ]),
                ),
              ),
            if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            if (!_loading && _items.length < _total) Center(child: TextButton(onPressed: _load, child: Text(context.tr('Load more (${_items.length} of $_total)', 'আরও দেখুন (${_items.length} / $_total)')))),
          ]),
        ),
      ),
    );
  }
}
