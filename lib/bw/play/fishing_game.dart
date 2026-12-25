import 'dart:math';

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../format.dart';
import '../i18n.dart';
import '../sfx.dart';
import 'play_scaffold.dart';
import 'play_wallet.dart';
import 'win_celebration.dart';

class FishKind {
  const FishKind(this.emoji, this.mult, this.size, this.speed, this.weight);
  final String emoji;
  final int mult;
  final double size;
  final double speed; // px / second
  final int weight;
}

const List<FishKind> kFishKinds = [
  FishKind('🐟', 2, 34, 70, 30),
  FishKind('🐠', 3, 36, 62, 24),
  FishKind('🐡', 5, 40, 52, 16),
  FishKind('🐢', 8, 46, 42, 10),
  FishKind('🦑', 12, 50, 38, 6),
  FishKind('🦈', 25, 64, 32, 3),
];

/// The big prize fish of each fishing game.
const Map<String, FishKind> kBossFish = {
  'dragon_fishing': FishKind('🐉', 50, 72, 26, 2),
  'fishing_world': FishKind('🐋', 40, 76, 24, 2),
  'fishing_panda': FishKind('🐼', 40, 62, 28, 2),
};

/// A hit on a fish with multiplier [mult] catches it with this probability (so the long-run return is 95%).
double fishCatchChance(int mult) => 0.95 / mult;

class _Fish {
  _Fish(this.kind, this.x, this.y, this.dir);
  final FishKind kind;
  double x, y;
  final int dir; // 1 = swimming right
}

class _Bubble {
  _Bubble(this.x, this.y, this.r, this.speed);
  double x, y;
  final double r, speed;
}

class _Fx {
  _Fx(this.pos, [this.text]);
  final Offset pos;
  final String? text;
  double age = 0;
}

class FishingGameScreen extends StatefulWidget {
  const FishingGameScreen({super.key, required this.game, this.rng});
  final Game game;
  final Random? rng;
  @override
  State<FishingGameScreen> createState() => _FishingGameScreenState();
}

class _FishingGameScreenState extends State<FishingGameScreen> with SingleTickerProviderStateMixin {
  static const bets = [10, 20, 50, 100, 200];
  late final Random _rng = widget.rng ?? Random();
  late final List<FishKind> _kinds = [...kFishKinds, if (kBossFish[widget.game.id] != null) kBossFish[widget.game.id]!];
  late final Ticker _ticker = createTicker(_onTick);
  final List<_Fish> _fish = [];
  final List<_Fx> _fx = [];
  final List<_Bubble> _bubbles = [];
  double _time = 0;
  Duration _last = Duration.zero;
  Size _arena = Size.zero;
  int _betIdx = 0;
  int _caught = 0;
  double _spawnIn = 0;

  int get _bet => bets[_betIdx];

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  FishKind _pickKind() {
    var r = _rng.nextInt(_kinds.fold(0, (a, k) => a + k.weight));
    for (final k in _kinds) {
      r -= k.weight;
      if (r < 0) return k;
    }
    return _kinds.first;
  }

  void _spawn({bool anywhere = false}) {
    final k = _pickKind();
    final dir = _rng.nextBool() ? 1 : -1;
    final y = _arena.height * (.1 + _rng.nextDouble() * .78);
    final x = anywhere ? _rng.nextDouble() * _arena.width : (dir == 1 ? -k.size : _arena.width + k.size);
    _fish.add(_Fish(k, x, y, dir));
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, .1);
    _last = elapsed;
    if (_arena.isEmpty) return;
    _time += dt;
    if (_bubbles.isEmpty) {
      for (var i = 0; i < 14; i++) {
        _bubbles.add(_Bubble(_rng.nextDouble() * _arena.width, _rng.nextDouble() * _arena.height, 2 + _rng.nextDouble() * 5, 14 + _rng.nextDouble() * 26));
      }
    }
    for (final b in _bubbles) {
      b.y -= b.speed * dt;
      b.x += sin(_time * 1.6 + b.r) * 6 * dt;
      if (b.y < -10) {
        b.y = _arena.height + 10;
        b.x = _rng.nextDouble() * _arena.width;
      }
    }
    if (_fish.isEmpty && _fx.isEmpty && _spawnIn == 0) {
      for (var i = 0; i < 7; i++) {
        _spawn(anywhere: true);
      }
    }
    for (final f in _fish) {
      f.x += f.dir * f.kind.speed * dt;
    }
    _fish.removeWhere((f) => f.x < -f.kind.size * 1.5 || f.x > _arena.width + f.kind.size * 1.5);
    _spawnIn -= dt;
    if (_fish.length < 8 && _spawnIn <= 0) {
      _spawn();
      _spawnIn = .5 + _rng.nextDouble() * 1.2;
    }
    for (final e in _fx) {
      e.age += dt;
    }
    _fx.removeWhere((e) => e.age > 1);
    setState(() {});
  }

  void _shoot(Offset p) {
    if (!playWallet.spend(_bet)) return notEnoughCoins(context);
    _fx.add(_Fx(p));
    Sfx.play('shoot', volume: .8);
    _Fish? target;
    var best = double.infinity;
    for (final f in _fish) {
      final d = (Offset(f.x, f.y) - p).distance;
      if (d <= f.kind.size / 2 + 14 && d < best) {
        best = d;
        target = f;
      }
    }
    if (target != null && _rng.nextDouble() < fishCatchChance(target.kind.mult)) {
      final win = _bet * target.kind.mult;
      playWallet.win(win);
      _fish.remove(target);
      _caught++;
      _fx.add(_Fx(Offset(target.x, target.y), '+${groupInt(win)}'));
      Sfx.play('coin');
      if (target.kind.mult >= 12) {
        final k = target.kind;
        showWinCelebration(context, amount: win, bet: _bet, subtitle: '${k.emoji} ×${k.mult} ${context.tr('caught!', 'ধরা পড়েছে!')}', quick: true);
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PlayScaffold(
      title: widget.game.name,
      child: Column(children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B8CE0), Color(0xFF0A3E9E), Color(0xFF031A5E)]),
                  border: Border.all(color: kPlayBorder, width: 2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: LayoutBuilder(builder: (context, box) {
                  _arena = box.biggest;
                  return GestureDetector(
                    key: const ValueKey('fish_arena'),
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => _shoot(d.localPosition),
                    child: Stack(clipBehavior: Clip.hardEdge, children: [
                      Positioned(left: 14, top: 12, child: Text('${context.tr('Caught', 'ধরা')}: $_caught', style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600))),
                      for (final b in _bubbles)
                        Positioned(left: b.x, top: b.y, child: Container(width: b.r * 2, height: b.r * 2, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .3), width: 1), color: Colors.white.withValues(alpha: .06)))),
                      for (final f in _fish)
                        Positioned(
                          left: f.x - f.kind.size / 2,
                          top: f.y - f.kind.size / 2 + sin(_time * 2.2 + f.x * .015) * 5,
                          width: f.kind.size,
                          height: f.kind.size + 14,
                          child: Column(children: [
                            Transform.rotate(angle: sin(_time * 5 + f.y) * .09, child: Transform.flip(flipX: f.dir > 0, child: Text(f.kind.emoji, style: TextStyle(fontSize: f.kind.size * .8, height: 1.1)))),
                            Text('×${f.kind.mult}', style: const TextStyle(color: kGold, fontSize: 10.5, fontWeight: FontWeight.w800)),
                          ]),
                        ),
                      for (final e in _fx)
                        Positioned(
                          left: e.pos.dx - 40,
                          top: e.pos.dy - 40 - (e.text == null ? 0 : e.age * 40),
                          width: 80,
                          height: 80,
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: (1 - e.age).clamp(0.0, 1.0),
                              child: e.text == null
                                  ? Center(child: Container(width: 14 + e.age * 50, height: 14 + e.age * 50, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2))))
                                  : Center(child: Text(e.text!, style: const TextStyle(color: kGold, fontSize: 20, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black54, blurRadius: 4)]))),
                            ),
                          ),
                        ),
                    ]),
                  );
                }),
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
          decoration: const BoxDecoration(color: Color(0xFF1E1114), border: Border(top: BorderSide(color: kPlayBorder))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            BetPicker(bets: bets, index: _betIdx, onChanged: (i) => setState(() => _betIdx = i)),
            const SizedBox(height: 4),
            Text(context.tr('Tap the water to shoot — each shot costs your bet', 'পানিতে ট্যাপ করে গুলি করুন — প্রতি গুলিতে বেট কাটে'), style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 11.5)),
          ]),
        ),
      ]),
    );
  }
}
