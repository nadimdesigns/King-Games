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
import 'super_ace_art.dart';
import 'super_ace_engine.dart';
import 'win_celebration.dart';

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

/// "Ace Royale": an original card-cascade slot. 5 reels x 4 rows (1,024 ways), golden cards that turn wild, winning cards
/// that vanish while new ones drop in under a rising multiplier, scatter coins for free games and an optional Buy Bonus.
/// All the maths lives in [SuperAceEngine]; this screen only plays the result back.
class SuperAceScreen extends StatefulWidget {
  const SuperAceScreen({super.key, required this.game, this.rng, this.intro = true});
  final Game game;
  final Random? rng;

  /// Show the loading / PLAY screen first.
  final bool intro;
  @override
  State<SuperAceScreen> createState() => _SuperAceScreenState();
}

class _SuperAceScreenState extends State<SuperAceScreen> with TickerProviderStateMixin {
  static const bets = [20, 50, 100, 200, 500, 1000];
  static const double _gap = 4;
  late final SuperAceEngine _engine = SuperAceEngine(widget.rng ?? Random());
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 480))..repeat(reverse: true);
  late final AnimationController _spark = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final AnimationController _beam = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final AnimationController _ticker = AnimationController(vsync: this, duration: const Duration(seconds: 11))..repeat();
  final List<Timer> _timers = [];
  List<_V> _views = [];
  List<Offset> _sparkAt = [];
  late bool _intro = widget.intro;
  int _betIdx = 0;
  bool _busy = false;
  bool _free = false;
  bool _turbo = false;
  bool _auto = false;
  bool _dim = false;
  int _freeNo = 0, _freeCount = 0;
  int _multIdx = -1;
  int _combo = 0;
  int _popup = 0;
  int _winShown = 0;
  double _cw = 70, _ch = 84;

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
    _spark.dispose();
    _beam.dispose();
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _wait(int ms) {
    final c = Completer<void>();
    _timers.add(Timer(Duration(milliseconds: (_turbo ? ms * .5 : ms).round()), () {
      if (!c.isCompleted) c.complete();
    }));
    return c.future;
  }

  /// Show [g]. Cards already on the board slide to their new place; new ones fall in from above.
  /// With [fresh] the old board first drops away and light beams sweep over the new one.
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
      if (fresh) _beam.forward(from: 0);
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
      final origins = <Offset>[
        for (final v in _views)
          if (st.winIds.contains(v.id)) Offset(v.col * (_cw + _gap) + _cw / 2, v.row * (_ch + _gap) + _ch / 2),
      ];
      setState(() {
        _multIdx = min(k, _mults.length - 1);
        _combo = k + 1;
        _dim = true;
        _sparkAt = origins;
        for (final v in _views) {
          v.winning = st.winIds.contains(v.id);
        }
      });
      _spark.forward(from: 0);
      Sfx.play('coin');
      await _wait(250);
      setState(() => _popup = st.win);
      await _wait(850);
      setState(() {
        _popup = 0;
        _dim = false;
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

  Future<void> _spin({bool buy = false}) async {
    if (_busy) return;
    final bet = _bet;
    if (!playWallet.spend(buy ? bet * kBuyCostMultiple : bet)) {
      _auto = false;
      return notEnoughCoins(context);
    }
    setState(() {
      _busy = true;
      _free = false;
      _multIdx = -1;
      _combo = 0;
      _winShown = 0;
    });
    Sfx.play('spin');
    final session = playSession(_engine, bet, buy: buy);
    await _playOutcome(session.main, fresh: true);
    if (!mounted) return;
    if (session.free.isNotEmpty) {
      await _banner(context.tr('FREE GAMES', 'ফ্রি গেম'), context.tr('${session.free.length} free games · multipliers ×2 ×4 ×6 ×10', '${session.free.length}টি ফ্রি গেম · মাল্টিপ্লায়ার ×২ ×৪ ×৬ ×১০'));
      if (!mounted) return;
      setState(() {
        _free = true;
        _freeCount = session.free.length;
      });
      for (var i = 0; i < session.free.length; i++) {
        setState(() {
          _freeNo = i + 1;
          _multIdx = -1;
          _combo = 0;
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
      final sub = session.free.isNotEmpty ? context.tr('Free games bonus!', 'ফ্রি গেম বোনাস!') : null;
      await showWinCelebration(context, amount: total, bet: bet, subtitle: sub);
    } else if (total > 0) {
      Sfx.play('win_small', volume: .8);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _multIdx = -1;
      _combo = 0;
    });
    if (_auto) {
      await _wait(700);
      if (mounted && _auto) _spin();
    }
  }

  Future<void> _buyBonus() async {
    if (_busy) return;
    final cost = _bet * kBuyCostMultiple;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF0C1F19),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: kSaGold, width: 2)),
        title: Text(context.tr('Buy Bonus', 'বাই বোনাস'), style: const TextStyle(color: kSaGold, fontWeight: FontWeight.w900)),
        content: Text(context.tr('Start the free games right away for ${groupInt(cost)} coins?', '${groupInt(cost)} কয়েনে এখনই ফ্রি গেম শুরু করবেন?'), style: const TextStyle(color: Colors.white)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(context.tr('Cancel', 'বাতিল'))),
          TextButton(key: const ValueKey('sa_buy_ok'), onPressed: () => Navigator.pop(c, true), child: Text(context.tr('Buy', 'কিনুন'), style: const TextStyle(color: kSaGold, fontWeight: FontWeight.w900))),
        ],
      ),
    );
    if (ok == true && mounted) _spin(buy: true);
  }

  @override
  Widget build(BuildContext context) {
    return PlayScaffold(
      title: kSaName,
      child: Stack(children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
          children: [
            _stage(context),
            const SizedBox(height: 8),
            _controls(context),
            const SizedBox(height: 14),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: _Rules()),
          ],
        ),
        if (_intro) Positioned.fill(child: _Intro(onPlay: () => setState(() => _intro = false))),
      ]),
    );
  }

  Widget _stage(BuildContext context) {
    final free = _free;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(children: [
        Positioned.fill(child: SaFelt(free: free)),
        SizedBox(width: double.infinity, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _plaque(context),
          _tickerStrip(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
            child: LayoutBuilder(builder: (context, box) {
              _cw = (box.maxWidth - 4 * _gap) / 5;
              _ch = _cw * 1.2;
              final w = _cw, h = _ch;
              return SizedBox(
                key: const ValueKey('sa_board'),
                width: box.maxWidth,
                height: 4 * h + 3 * _gap,
                child: ClipRect(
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
                        child: _CardCell(v: v, pulse: _pulse, dim: _dim && !v.winning),
                      ),
                    Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: SaBeamPainter(_beam, .09)))),
                    Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: SaSparkPainter(_spark, _sparkAt)))),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: FadeTransition(opacity: a, child: c)),
                          child: _popup > 0 ? _ComboPopup(key: ValueKey('p$_combo$_popup'), combo: _combo, amount: _popup) : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ]),
                ),
              );
            }),
          ),
        ])),
        Positioned(
          right: 8,
          top: 6,
          child: _BuyBadge(onTap: _busy ? null : _buyBonus),
        ),
      ]),
    );
  }

  Widget _plaque(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF17805F), kSaMaroon]), border: Border(bottom: BorderSide(color: kSaGold, width: 2))),
      child: Column(children: [
        const Center(child: SaTitle(kSaName, size: 26)),
        const SizedBox(height: 6),
        Center(child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(gradient: LinearGradient(colors: _free ? const [Color(0xFFFF8AD8), Color(0xFF3EE0B0)] : const [Color(0xFFFFD08A), Color(0xFFFF8A3D)]), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white, width: 1.4)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < _mults.length; i++)
              AnimatedScale(
                scale: i == _multIdx ? 1.25 : 1,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  decoration: BoxDecoration(color: i == _multIdx ? const Color(0xFF3A0A00) : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                  child: Text('×${_mults[i]}', style: TextStyle(color: i == _multIdx ? const Color(0xFFFFD08A) : const Color(0xFF3A1A00), fontSize: 16, fontWeight: FontWeight.w900, height: 1.2)),
                ),
              ),
          ]),
        )),
      ]),
    );
  }

  Widget _tickerStrip(BuildContext context) {
    final text = _free ? context.tr('FREE GAMES $_freeNo / $_freeCount  ·  golden cards are everywhere  ·  multipliers ×2 ×4 ×6 ×10', 'ফ্রি গেম $_freeNo / $_freeCount  ·  সোনালি কার্ড বেশি  ·  মাল্টিপ্লায়ার ×২ ×৪ ×৬ ×১০') : context.tr('Get a golden card and it may turn WILD  ·  collect 3 scatter coins for 10 free games  ·  every combo raises the multiplier', 'সোনালি কার্ড জিতলে WILD হতে পারে  ·  ৩টি স্ক্যাটার কয়েনে ১০টি ফ্রি গেম  ·  প্রতি কম্বোতে মাল্টিপ্লায়ার বাড়ে');
    return Container(
      height: 24,
      color: Colors.black.withValues(alpha: .38),
      child: ClipRect(
        child: LayoutBuilder(builder: (context, box) {
          return AnimatedBuilder(
            animation: _ticker,
            builder: (context, _) => OverflowBox(
              maxWidth: double.infinity,
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: Offset(box.maxWidth - _ticker.value * (box.maxWidth + 760), 0),
                child: Text(text, softWrap: false, style: TextStyle(color: _free ? const Color(0xFFFFB8F0) : const Color(0xFFE0E6FF), fontSize: 12, fontWeight: FontWeight.w600, height: 2)),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _controls(BuildContext context) {
    final lit = _winShown > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF126B50), Color(0xFF08261E)]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kSaGold.withValues(alpha: .7), width: 1.6),
      ),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(context.tr('WIN', 'জিত'), style: const TextStyle(color: Color(0xFFD9FFEF), fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1)),
          const SizedBox(width: 10),
          TweenAnimationBuilder<double>(
            tween: Tween(end: _winShown.toDouble()),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => Text(groupInt(v.round()), key: const ValueKey('sa_win'), style: TextStyle(color: lit ? kSaGold : Colors.white, fontSize: 26, fontWeight: FontWeight.w900, shadows: lit ? [Shadow(color: kSaGold.withValues(alpha: .6), blurRadius: 12)] : null)),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(context.tr('BET', 'বেট'), style: const TextStyle(color: Color(0xFFD9FFEF), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
              FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _MiniBtn(icon: Icons.remove_rounded, onTap: _busy || _betIdx == 0 ? null : () => setState(() => _betIdx--)),
                SizedBox(width: 62, child: Text(groupInt(_bet), key: const ValueKey('sa_bet'), textAlign: TextAlign.center, style: const TextStyle(color: kSaGold, fontSize: 20, fontWeight: FontWeight.w900))),
                _MiniBtn(icon: Icons.add_rounded, onTap: _busy || _betIdx == bets.length - 1 ? null : () => setState(() => _betIdx++)),
              ])),
            ]),
          ),
          SaSpinButton(key: const ValueKey('sa_spin'), busy: _busy, onTap: _busy ? null : _spin),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _Toggle(key: const ValueKey('sa_auto'), icon: Icons.autorenew_rounded, label: context.tr('AUTO', 'অটো'), on: _auto, onTap: () {
                setState(() => _auto = !_auto);
                if (_auto && !_busy) _spin();
              }),
              const SizedBox(width: 10),
              _Toggle(key: const ValueKey('sa_turbo'), icon: Icons.bolt_rounded, label: context.tr('TURBO', 'টার্বো'), on: _turbo, onTap: () => setState(() => _turbo = !_turbo)),
            ]),
          ),
        ]),
      ]),
    );
  }
}

/// The big round gold SPIN button. [onTap] is null while a spin is running.
class SaSpinButton extends StatelessWidget {
  const SaSpinButton({super.key, required this.onTap, required this.busy});
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: busy ? .93 : 1,
        duration: const Duration(milliseconds: 200),
        child: Container(
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(center: Alignment(-.3, -.4), colors: [Color(0xFFFFF4A8), Color(0xFFFFB04A), Color(0xFFD97A00)]),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [BoxShadow(color: kSaGold.withValues(alpha: busy ? .25 : .8), blurRadius: busy ? 8 : 20)],
          ),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: busy ? 1 : 0),
              duration: const Duration(milliseconds: 300),
              builder: (context, v, child) => Opacity(opacity: 1 - .4 * v, child: child),
              child: busy ? const _Spinner() : const Icon(Icons.play_arrow_rounded, size: 52, color: Color(0xFF5A2A00)),
            ),
          ),
        ),
      ),
    );
  }
}

class _Spinner extends StatefulWidget {
  const _Spinner();
  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: _c, child: const Icon(Icons.autorenew_rounded, size: 46, color: Color(0xFF5A2A00)));
}

class _MiniBtn extends StatelessWidget {
  const _MiniBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? .4 : 1,
          child: Container(width: 30, height: 30, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF0D4A39), border: Border.all(color: kSaGold, width: 1.4)), child: Icon(icon, size: 18, color: Colors.white)),
        ),
      );
}

class _Toggle extends StatelessWidget {
  const _Toggle({super.key, required this.icon, required this.label, required this.on, required this.onTap});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 42,
            height: 42,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: on ? const LinearGradient(colors: [Color(0xFFFFD08A), Color(0xFFFF8A3D)]) : null, color: on ? null : const Color(0xFF0D4A39), border: Border.all(color: on ? Colors.white : const Color(0xFF5FC9A0), width: 1.6), boxShadow: on ? [BoxShadow(color: kSaGold.withValues(alpha: .6), blurRadius: 10)] : null),
            child: Icon(icon, size: 24, color: on ? const Color(0xFF3A1A00) : Colors.white),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: on ? kSaGold : const Color(0xFF8FD9BC), fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: .5)),
        ]),
      );
}

class _BuyBadge extends StatelessWidget {
  const _BuyBadge({required this.onTap});
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const ValueKey('sa_buy'),
        onTap: onTap,
        child: Floaty(
          amplitude: 2.5,
          child: Opacity(
            opacity: onTap == null ? .5 : 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(shape: BoxShape.rectangle, borderRadius: BorderRadius.circular(14), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFF5C5C), Color(0xFFB0101E)]), border: Border.all(color: kSaGold, width: 1.8), boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 2))]),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(context.tr('BUY', 'বাই'), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, height: 1)),
                Text(context.tr('BONUS', 'বোনাস'), style: const TextStyle(color: Color(0xFFFFD08A), fontSize: 11, fontWeight: FontWeight.w900, height: 1.1)),
              ]),
            ),
          ),
        ),
      );
}

/// "COMBO n" plus the amount that combo paid, in the middle of the board.
class _ComboPopup extends StatelessWidget {
  const _ComboPopup({super.key, required this.combo, required this.amount});
  final int combo, amount;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SaTitle('COMBO $combo', size: 20, color: const Color(0xFFFFB74D)),
        const SizedBox(height: 2),
        Text(groupInt(amount), style: const TextStyle(color: Color(0xFFFFD08A), fontSize: 54, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, shadows: [Shadow(color: Color(0xFFD35400), blurRadius: 18), Shadow(color: Colors.black, offset: Offset(0, 4), blurRadius: 4)])),
      ]),
    );
  }
}

class _CardCell extends StatelessWidget {
  const _CardCell({required this.v, required this.pulse, required this.dim});
  final _V v;
  final Animation<double> pulse;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: v.dying ? 0 : 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeIn,
      child: AnimatedOpacity(
        opacity: v.dying ? 0 : (dim ? .28 : 1),
        duration: const Duration(milliseconds: 300),
        child: AnimatedBuilder(
          animation: pulse,
          builder: (context, child) => Transform.scale(scale: v.winning ? 1 + .09 * pulse.value : 1, child: child),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            transitionBuilder: (child, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: FadeTransition(opacity: a, child: child)),
            child: _shine(SaCardFace(key: ValueKey('${v.sym}_${v.golden}'), sym: v.sym, golden: v.golden, glow: v.winning)),
          ),
        ),
      ),
    );
  }

  Widget _shine(Widget face) => (v.golden || v.sym == kWild) ? Shine(key: ValueKey('s${v.sym}_${v.golden}'), period: Duration(milliseconds: v.sym == kWild ? 1800 : 2600), strength: .6, child: face) : face;
}

/// Loading bar, then PLAY.
class _Intro extends StatelessWidget {
  const _Intro({required this.onPlay});
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.3), radius: 1.1, colors: [Color(0xFF126B50), Color(0xFF06150F)])),
      child: Stack(children: [
        const Positioned.fill(child: CustomPaint(painter: SaDamaskPainter())),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Floaty(amplitude: 6, child: const SaTitle(kSaName, size: 46)),
            const SizedBox(height: 8),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (final s in const ['♠', '♥', '♣', '♦']) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(s, style: TextStyle(fontSize: 30, color: s == '♥' || s == '♦' ? const Color(0xFFFF5C7A) : Colors.white))),
            ]),
            const SizedBox(height: 40),
            SizedBox(
              height: 60,
              width: 240,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: 1),
                duration: const Duration(milliseconds: 1800),
                curve: Curves.easeInOut,
                builder: (context, v, _) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: v < 1
                      ? Column(key: const ValueKey('load'), children: [
                          ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: v, minHeight: 10, backgroundColor: Colors.white12, color: kSaGold)),
                          const SizedBox(height: 8),
                          Text('${context.tr('Loading', 'লোড হচ্ছে')}… ${(v * 100).round()}%', style: const TextStyle(color: Color(0xFFBFF0DC), fontSize: 12)),
                        ])
                      : GestureDetector(
                          key: const ValueKey('sa_play'),
                          onTap: onPlay,
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD08A), Color(0xFFFF8A3D)]), borderRadius: BorderRadius.circular(30), border: Border.all(color: Colors.white, width: 2.4), boxShadow: [BoxShadow(color: kSaGold.withValues(alpha: .7), blurRadius: 22)]),
                            child: Text(context.tr('PLAY', 'খেলুন'), style: const TextStyle(color: Color(0xFF3A1A00), fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2)),
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Text(context.tr('Free to play · play coins have no real value', 'ফ্রি গেম · প্লে কয়েনের কোনো বাস্তব মূল্য নেই'), style: const TextStyle(color: Color(0xFF7FB8A0), fontSize: 11.5)),
          ]),
        ),
      ]),
    );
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
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1FAF86), Color(0xFF0A4F3C)]),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: const Color(0xFFFFD08A), width: 3),
              boxShadow: [BoxShadow(color: const Color(0xFF3EE0B0).withValues(alpha: .7), blurRadius: 40)],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('🪙 🪙 🪙', style: TextStyle(fontSize: 26)),
                const SizedBox(height: 6),
                Shine(
                  period: const Duration(milliseconds: 1600),
                  strength: .7,
                  child: Text(widget.title, key: const ValueKey('sa_banner'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFD08A), fontSize: 36, fontStyle: FontStyle.italic, fontWeight: FontWeight.w900, shadows: [Shadow(color: Color(0xFF0A4F3C), offset: Offset(0, 3))])),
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
        Text(context.tr('HOW TO PLAY', 'কীভাবে খেলবেন'), style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 6),
        line('Match 3 or more of the same card on neighbouring reels, starting from the left. Every card in a reel counts: 1,024 ways to win.', 'বাঁ দিক থেকে পাশাপাশি রিলে একই কার্ড ৩টি বা বেশি মেলান। ১,০২৪ উপায়ে জেতা যায়।'),
        line('Winning cards disappear and new ones drop in. Each combo in a chain raises the multiplier: ×1 ×2 ×3 ×5.', 'জেতা কার্ড মিলিয়ে যায়, নতুন কার্ড পড়ে। প্রতি কম্বোতে মাল্টিপ্লায়ার বাড়ে: ×১ ×২ ×৩ ×৫।'),
        line('Golden cards (reels 2–4) turn WILD when they are part of a win and stay on the board.', 'সোনালি কার্ড (রিল ২–৪) জিতলে WILD হয়ে বোর্ডে থেকে যায়।'),
        line('3 or more SCATTER coins anywhere give 10 free games with bigger multipliers: ×2 ×4 ×6 ×10.', 'যেকোনো জায়গায় ৩টি SCATTER কয়েন এলে ১০টি ফ্রি গেম, মাল্টিপ্লায়ার ×২ ×৪ ×৬ ×১০।'),
        line('BUY BONUS starts the free games straight away for $kBuyCostMultiple× your bet.', 'BUY BONUS দিয়ে বেটের $kBuyCostMultiple গুণ দামে সরাসরি ফ্রি গেম শুরু করুন।'),
        const SizedBox(height: 8),
        Text(context.tr('PAYS PER WAY (× bet)  ·  3 / 4 / 5 cards', 'প্রতি ওয়ে পে (× বেট)  ·  ৩ / ৪ / ৫ কার্ড'), style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .5)),
        const SizedBox(height: 6),
        Wrap(spacing: 18, runSpacing: 6, children: [
          for (var s = kNormalSymbols - 1; s >= 0; s--)
            Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 22, height: 28, child: SaCardFace(sym: s)),
              const SizedBox(width: 6),
              Text(kPays[s].map((p) => (p * kPayScale).toStringAsFixed(2)).join(' / '), style: const TextStyle(color: Colors.white, fontSize: 11.5)),
            ]),
        ]),
      ]),
    );
  }
}
