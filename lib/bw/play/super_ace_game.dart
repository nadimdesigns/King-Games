import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../format.dart';
import '../i18n.dart';
import '../sfx.dart';
import '../widgets/motion.dart';
import 'play_scaffold.dart';
import 'play_wallet.dart';
import 'super_ace_engine.dart';
import 'win_celebration.dart';

const _suits = ['♣', '♦', '♥', '♠'];
const _faces = ['J', 'Q', 'K', 'A'];
const _faceColors = [Color(0xFF1B5FE0), Color(0xFF8E2DE2), Color(0xFFD7263D), Color(0xFFE08A00)];

/// One card on the board. Mutated while animating; the widget tree reads it on each setState.
class _V {
  _V(this.id, this.sym, this.golden, this.col, this.row);
  final int id;
  int sym;
  bool golden;
  int col;
  double row;
  bool dying = false;
  bool winning = false;
}

/// "Super Ace" style card slot: 5 reels x 4 rows (1,024 ways), golden cards turn wild, winning cards vanish and new ones drop in
/// with a growing multiplier, 3+ scatters give free spins. All maths lives in [SuperAceEngine].
class SuperAceScreen extends StatefulWidget {
  const SuperAceScreen({super.key, required this.game, this.rng});
  final Game game;
  final Random? rng;
  @override
  State<SuperAceScreen> createState() => _SuperAceScreenState();
}

class _SuperAceScreenState extends State<SuperAceScreen> with SingleTickerProviderStateMixin {
  static const bets = [20, 50, 100, 200, 500, 1000];
  static const double _gap = 5;
  late final SuperAceEngine _engine = SuperAceEngine(widget.rng ?? Random());
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 480))..repeat(reverse: true);
  final List<Timer> _timers = [];
  List<_V> _views = [];
  int _betIdx = 0;
  bool _busy = false;
  bool _free = false;
  int _freeNo = 0, _freeCount = 0;
  int _multIdx = -1;
  int _winShown = 0;
  String _msg = '';

  int get _bet => bets[_betIdx];
  List<int> get _mults => _free ? kFreeMultipliers : kMainMultipliers;

  @override
  void initState() {
    super.initState();
    final g = _engine.freshGrid();
    _views = [for (var c = 0; c < kCols; c++) for (var r = 0; r < kRows; r++) _V(g[c][r].id, g[c][r].sym, g[c][r].golden, c, r.toDouble())];
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _wait(int ms) {
    final c = Completer<void>();
    _timers.add(Timer(Duration(milliseconds: ms), () {
      if (!c.isCompleted) c.complete();
    }));
    return c.future;
  }

  /// Show [g]. Cards already on the board slide to their new place; new ones fall in from above.
  /// With [fresh] the old board first drops away.
  Future<void> _setGrid(Grid g, {bool fresh = false}) async {
    if (fresh) {
      setState(() {
        for (final v in _views) {
          v.row = kRows + 1.6;
          v.winning = false;
        }
      });
      await _wait(420);
      _views = [];
    }
    final byId = {for (final v in _views) v.id: v};
    final next = <_V>[];
    final entering = <(_V, double)>[];
    for (var c = 0; c < kCols; c++) {
      for (var r = 0; r < kRows; r++) {
        final cell = g[c][r];
        final v = byId[cell.id];
        if (v != null) {
          v.col = c;
          v.row = r.toDouble();
          v.sym = cell.sym;
          v.golden = cell.golden;
          v.winning = false;
          next.add(v);
        } else {
          final nv = _V(cell.id, cell.sym, cell.golden, c, r - kRows - 1.5);
          next.add(nv);
          entering.add((nv, r.toDouble()));
        }
      }
    }
    setState(() => _views = next);
    if (entering.isNotEmpty) {
      await _wait(40);
      Sfx.play('tick', volume: .6);
      setState(() {
        for (final (v, r) in entering) {
          v.row = r;
        }
      });
      await _wait(560 + (fresh ? kCols * 70 : 0));
    }
  }

  Future<void> _playOutcome(SpinOutcome o, {required bool fresh}) async {
    await _setGrid(o.initial, fresh: fresh);
    for (var k = 0; k < o.steps.length - 1; k++) {
      final st = o.steps[k];
      if (st.lines.isEmpty) break;
      setState(() {
        _multIdx = min(k, _mults.length - 1);
        for (final v in _views) {
          v.winning = st.winIds.contains(v.id);
        }
      });
      Sfx.play('coin');
      await _wait(780);
      setState(() {
        _winShown += st.win;
        for (final v in _views) {
          if (!st.winIds.contains(v.id)) continue;
          v.winning = false;
          if (st.wildIds.contains(v.id)) {
            v.sym = kWild;
            v.golden = false;
          } else {
            v.dying = true;
          }
        }
      });
      await _wait(380);
      setState(() => _views.removeWhere((v) => v.dying));
      await _setGrid(o.steps[k + 1].grid);
      await _wait(160);
    }
    if (o.total > 0) playWallet.win(o.total);
  }

  Future<void> _banner(String title, String sub) {
    Sfx.play('win_big');
    Sfx.buzz(heavy: true);
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'banner',
      barrierColor: Colors.black.withValues(alpha: .6),
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (c, a, _, child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (c, _, _) => _Banner(title: title, sub: sub),
    );
  }

  Future<void> _spin() async {
    if (_busy) return;
    if (!playWallet.spend(_bet)) return notEnoughCoins(context);
    final bet = _bet;
    setState(() {
      _busy = true;
      _free = false;
      _multIdx = -1;
      _winShown = 0;
      _msg = '';
    });
    Sfx.play('spin');
    final session = playSession(_engine, bet);
    await _playOutcome(session.main, fresh: true);
    if (!mounted) return;
    if (session.free.isNotEmpty) {
      await _banner(context.tr('FREE SPINS', 'ফ্রি স্পিন'), context.tr('${session.free.length} free spins · wins ×2 ×4 ×6 ×10', '${session.free.length}টি ফ্রি স্পিন · জিত ×২ ×৪ ×৬ ×১০'));
      if (!mounted) return;
      setState(() {
        _free = true;
        _freeCount = session.free.length;
      });
      for (var i = 0; i < session.free.length; i++) {
        setState(() {
          _freeNo = i + 1;
          _multIdx = -1;
        });
        await _wait(450);
        await _playOutcome(session.free[i], fresh: true);
        if (!mounted) return;
        await _wait(350);
        if (!mounted) return;
      }
      setState(() => _free = false);
    }
    final total = session.total;
    if (total > bet) {
      final sub = session.free.isNotEmpty ? context.tr('Free spins bonus!', 'ফ্রি স্পিন বোনাস!') : null;
      await showWinCelebration(context, amount: total, bet: bet, subtitle: sub);
    } else if (total > 0) {
      Sfx.play('win_small', volume: .8);
    }
    if (!mounted) return;
    final msg = total > 0 ? context.tr('You won ${groupInt(total)}', 'আপনি জিতেছেন ${groupInt(total)}') : context.tr('No win — try again', 'জেতেননি — আবার চেষ্টা করুন');
    setState(() {
      _busy = false;
      _multIdx = -1;
      _msg = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final purple = _free;
    return PlayScaffold(
      title: widget.game.name,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          _MultiplierBar(values: _mults, active: _multIdx, free: _free),
          const SizedBox(height: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: purple ? const [Color(0xFF3B1388), Color(0xFF1A0A4A)] : const [Color(0xFF0A1A7A), Color(0xFF050E52)]),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: purple ? const Color(0xFFB650F7) : kPlayBorder, width: 2),
              boxShadow: [BoxShadow(color: (purple ? const Color(0xFFB650F7) : const Color(0xFF2A44D0)).withValues(alpha: .4), blurRadius: 18)],
            ),
            child: Column(children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                child: purple
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(context.tr('FREE SPIN $_freeNo / $_freeCount', 'ফ্রি স্পিন $_freeNo / $_freeCount'), style: const TextStyle(color: Color(0xFFFFE066), fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1)),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              LayoutBuilder(builder: (context, box) {
                final w = (box.maxWidth - 4 * _gap) / 5;
                final h = w * 1.3;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    key: const ValueKey('sa_board'),
                    width: box.maxWidth,
                    height: 4 * h + 3 * _gap,
                    child: Stack(children: [
                      for (final v in _views)
                        AnimatedPositioned(
                          key: ValueKey(v.id),
                          duration: Duration(milliseconds: 380 + v.col * 60),
                          curve: Curves.easeOutBack,
                          left: v.col * (w + _gap),
                          top: v.row * (h + _gap),
                          width: w,
                          height: h,
                          child: _CardCell(v: v, pulse: _pulse),
                        ),
                    ]),
                  ),
                );
              }),
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: const Color(0xFF000B3A), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFF3A74FF), width: 1.3)),
            child: Row(children: [
              Text(context.tr('WIN', 'জিত'), style: const TextStyle(color: Color(0xFF9FB0FF), fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
              const SizedBox(width: 10),
              Expanded(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _winShown.toDouble()),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => Text(groupInt(v.round()), key: const ValueKey('sa_win'), style: TextStyle(color: _winShown > 0 ? kGold : Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                ),
              ),
              if (_msg.isNotEmpty && !_busy) Flexible(child: Text(_msg, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF9FB0FF), fontSize: 12))),
            ]),
          ),
          const SizedBox(height: 12),
          Center(child: BetPicker(bets: bets, index: _betIdx, enabled: !_busy, onChanged: (i) => setState(() => _betIdx = i))),
          const SizedBox(height: 12),
          PlayButton(key: const ValueKey('sa_spin'), label: _busy ? (_free ? 'FREE SPIN' : '…') : 'SPIN', height: 58, onTap: _busy ? null : _spin),
          const SizedBox(height: 16),
          const _Rules(),
        ],
      ),
    );
  }
}

class _MultiplierBar extends StatelessWidget {
  const _MultiplierBar({required this.values, required this.active, required this.free});
  final List<int> values;
  final int active;
  final bool free;

  @override
  Widget build(BuildContext context) {
    return FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text('1024 ${context.tr('WAYS', 'ওয়ে')}', style: const TextStyle(color: Color(0xFF9FB0FF), fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1)),
      const SizedBox(width: 14),
      for (var i = 0; i < values.length; i++)
        AnimatedScale(
          scale: i == active ? 1.18 : 1,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              gradient: i == active ? const LinearGradient(colors: [Color(0xFFFFE066), Color(0xFFFF9F1A)]) : null,
              color: i == active ? null : const Color(0xFF0E1D86),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: i == active ? Colors.white : (free ? const Color(0xFFB650F7) : kPlayBorder)),
              boxShadow: i == active ? [BoxShadow(color: kGold.withValues(alpha: .6), blurRadius: 10)] : null,
            ),
            child: Text('×${values[i]}${i == values.length - 1 ? '+' : ''}', style: TextStyle(color: i == active ? const Color(0xFF3A2200) : Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
          ),
        ),
    ]));
  }
}

class _CardCell extends StatelessWidget {
  const _CardCell({required this.v, required this.pulse});
  final _V v;
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: v.dying ? 0 : 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeIn,
      child: AnimatedOpacity(
        opacity: v.dying ? 0 : 1,
        duration: const Duration(milliseconds: 300),
        child: AnimatedBuilder(
          animation: pulse,
          builder: (context, child) => Transform.scale(scale: v.winning ? 1 + .07 * pulse.value : 1, child: child),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            transitionBuilder: (child, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: FadeTransition(opacity: a, child: child)),
            child: _Face(key: ValueKey('${v.sym}_${v.golden}'), sym: v.sym, golden: v.golden, glow: v.winning),
          ),
        ),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({super.key, required this.sym, required this.golden, required this.glow});
  final int sym;
  final bool golden;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight;
      final wild = sym == kWild, scatter = sym == kScatter;
      Widget content;
      List<Color> bg;
      Color border;
      if (wild) {
        bg = const [Color(0xFF8E2DE2), Color(0xFF3A0CA3)];
        border = const Color(0xFFFFE066);
        content = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('🃏', style: TextStyle(fontSize: h * .42)),
          Text('WILD', style: TextStyle(color: const Color(0xFFFFE066), fontSize: h * .15, fontWeight: FontWeight.w900, letterSpacing: .5)),
        ]);
      } else if (scatter) {
        bg = const [Color(0xFFFFE066), Color(0xFFFF8A00)];
        border = Colors.white;
        content = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('⭐', style: TextStyle(fontSize: h * .42)),
          Text('SCATTER', style: TextStyle(color: const Color(0xFF5A2A00), fontSize: h * .12, fontWeight: FontWeight.w900)),
        ]);
      } else {
        bg = golden ? const [Color(0xFFFFF4B0), Color(0xFFFFC21A)] : const [Color(0xFFFFFFFF), Color(0xFFE6ECFF)];
        border = golden ? const Color(0xFFFFB400) : const Color(0xFFB8C4F0);
        if (sym < 4) {
          final red = sym == 1 || sym == 2;
          content = Text(_suits[sym], style: TextStyle(color: red ? const Color(0xFFD7263D) : const Color(0xFF14141C), fontSize: h * .55, height: 1));
        } else {
          final i = sym - 4;
          content = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(_faces[i], style: TextStyle(color: _faceColors[i], fontSize: h * .46, fontWeight: FontWeight.w900, height: 1)),
            Text(_suits[(sym + 1) % 4], style: TextStyle(color: (sym + 1) % 4 == 1 || (sym + 1) % 4 == 2 ? const Color(0xFFD7263D) : const Color(0xFF14141C), fontSize: h * .22, height: 1)),
          ]);
        }
      }
      Widget card = Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: bg),
          borderRadius: BorderRadius.circular(h * .12),
          border: Border.all(color: glow ? kGold : border, width: golden || glow ? 3 : 1.6),
          boxShadow: [BoxShadow(color: glow ? kGold.withValues(alpha: .9) : (golden ? const Color(0xFFFFB400).withValues(alpha: .5) : Colors.black26), blurRadius: glow ? 14 : (golden ? 8 : 3))],
        ),
        child: content,
      );
      if (golden || wild || scatter) card = Shine(period: Duration(milliseconds: wild ? 1800 : 2600), strength: .6, child: card);
      return card;
    });
  }
}

class _Banner extends StatefulWidget {
  const _Banner({required this.title, required this.sub});
  final String title, sub;
  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  Timer? _close;

  @override
  void initState() {
    super.initState();
    _close = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).maybePop(),
      child: Center(
        child: ScaleTransition(
          scale: CurvedAnimation(parent: _c, curve: Curves.elasticOut),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 30),
            padding: const EdgeInsets.fromLTRB(26, 22, 26, 22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8E2DE2), Color(0xFF3A0CA3)]),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: const Color(0xFFFFE066), width: 3),
              boxShadow: [BoxShadow(color: const Color(0xFFB650F7).withValues(alpha: .7), blurRadius: 40)],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('⭐ ⭐ ⭐', style: TextStyle(fontSize: 26)),
                const SizedBox(height: 6),
                Shine(
                  period: const Duration(milliseconds: 1600),
                  strength: .7,
                  child: Text(widget.title, key: const ValueKey('sa_banner'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFE066), fontSize: 36, fontStyle: FontStyle.italic, fontWeight: FontWeight.w900, shadows: [Shadow(color: Color(0xFF3A0CA3), offset: Offset(0, 3))])),
                ),
                const SizedBox(height: 6),
                Text(widget.sub, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rules extends StatelessWidget {
  const _Rules();

  @override
  Widget build(BuildContext context) {
    Widget line(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('◆ ', style: TextStyle(color: kGold, fontSize: 11)),
            Expanded(child: Text(context.tr(a, b), style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35))),
          ]),
        );
    return PlayPanel(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('HOW TO PLAY', 'কীভাবে খেলবেন'), style: const TextStyle(color: Color(0xFF9FB0FF), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 6),
        line('Match 3 or more of the same card on neighbouring reels, starting from the left. Every card in a row counts: 1,024 ways to win.', 'বাঁ দিক থেকে পাশাপাশি রিলে একই কার্ড ৩টি বা বেশি মেলান। ১,০২৪ উপায়ে জেতা যায়।'),
        line('Winning cards disappear and new ones drop in. Each win in a chain raises the multiplier: ×1 ×2 ×3 ×5.', 'জেতা কার্ড মিলিয়ে যায়, নতুন কার্ড পড়ে। প্রতি ধাপে মাল্টিপ্লায়ার বাড়ে: ×১ ×২ ×৩ ×৫।'),
        line('Golden cards (reels 2–4) turn WILD when they are part of a win and stay on the board.', 'সোনালি কার্ড (রিল ২–৪) জিতলে WILD হয়ে বোর্ডে থেকে যায়।'),
        line('3 or more SCATTER anywhere give 10 free spins with bigger multipliers: ×2 ×4 ×6 ×10.', 'যেকোনো জায়গায় ৩টি SCATTER এলে ১০টি ফ্রি স্পিন, মাল্টিপ্লায়ার ×২ ×৪ ×৬ ×১০।'),
        const SizedBox(height: 8),
        Text(context.tr('PAYS PER WAY (× bet)  ·  3 / 4 / 5 cards', 'প্রতি ওয়ে পে (× বেট)  ·  ৩ / ৪ / ৫ কার্ড'), style: const TextStyle(color: Color(0xFF9FB0FF), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .5)),
        const SizedBox(height: 6),
        Wrap(spacing: 18, runSpacing: 6, children: [
          for (var s = kNormalSymbols - 1; s >= 0; s--)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(s < 4 ? _suits[s] : _faces[s - 4], style: TextStyle(color: s < 4 ? ((s == 1 || s == 2) ? const Color(0xFFFF5C7A) : Colors.white) : _faceColors[s - 4], fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(width: 6),
              Text(kPays[s].map((p) => (p * kPayScale).toStringAsFixed(2)).join(' / '), style: const TextStyle(color: Colors.white, fontSize: 11.5)),
            ]),
        ]),
      ]),
    );
  }
}
