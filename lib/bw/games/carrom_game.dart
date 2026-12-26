import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'ball_physics.dart';
import 'play_kit.dart';

const _board = 100.0; // the board is 100 x 100 units
const _coinR = 2.5, _strikerR = 3.3, _pocketR = 5.2;
const _maxPull = 34.0, _maxSpeed = 135.0;
const _baseY = [14.0, 86.0]; // [computer, player] baseline

/// Carrom: flick the striker, pocket your white coins before the computer clears the black ones. The queen (red) is worth 3.
class CarromGameScreen extends StatelessWidget {
  const CarromGameScreen({super.key, this.seed});
  final int? seed;
  @override
  Widget build(BuildContext context) => GameFrame(
        id: 'carrom',
        title: context.tr('Carrom', 'ক্যারম'),
        hint: context.tr('Slide the striker, then drag back and let go to flick. Pocket the white coins.', 'স্ট্রাইকার সরান, পিছনে টেনে ছেড়ে দিন। সাদা গুটি পকেটে ফেলুন।'),
        child: CarromGame(seed: seed),
      );
}

enum CarromPhase { aiming, moving, computer, over }

class CarromGame extends StatefulWidget {
  const CarromGame({super.key, this.seed});
  final int? seed;
  @override
  State<CarromGame> createState() => CarromGameState();
}

class CarromGameState extends State<CarromGame> with SingleTickerProviderStateMixin, GameLoop {
  late final math.Random _rng = math.Random(widget.seed);
  final BallTable _table = BallTable(
    bounds: const Rect.fromLTWH(0, 0, _board, _board),
    pockets: const [Offset(2.6, 2.6), Offset(_board - 2.6, 2.6), Offset(2.6, _board - 2.6), Offset(_board - 2.6, _board - 2.6)],
    pocketR: _pocketR,
    friction: .36,
    wall: .72,
  );
  List<Ball> coins = [];
  late Ball striker;
  CarromPhase phase = CarromPhase.aiming;
  bool playerTurn = true;
  double strikerX = 50;
  Offset? aimFrom, aimTo;
  int myScore = 0, aiScore = 0, myLeft = 9, aiLeft = 9, fouls = 0;
  String message = '';
  bool newBest = false;
  final List<Ball> _droppedThisShot = [];
  double _aiWait = 0;
  int get finalScore => math.max(0, myScore * 10 + (myLeft == 0 ? 50 : 0) - fouls * 10);

  @override
  void initState() {
    super.initState();
    _setup();
    startLoop();
  }

  void _setup() {
    coins = [Ball(p: const Offset(50, 50), r: _coinR, kind: 3, tag: 'queen')];
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      coins.add(Ball(p: Offset(50 + 6.2 * math.cos(a), 50 + 6.2 * math.sin(a)), r: _coinR, kind: i.isEven ? 1 : 2));
    }
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6 + math.pi / 12;
      coins.add(Ball(p: Offset(50 + 11.4 * math.cos(a), 50 + 11.4 * math.sin(a)), r: _coinR, kind: i.isEven ? 2 : 1));
    }
    phase = CarromPhase.aiming;
    playerTurn = true;
    myScore = aiScore = fouls = 0;
    myLeft = aiLeft = 9;
    newBest = false;
    message = '';
    aimFrom = aimTo = null;
    _placeStriker(50);
  }

  void _placeStriker(double x) {
    strikerX = x.clamp(16.0, 84.0);
    striker = Ball(p: Offset(strikerX, _baseY[playerTurn ? 1 : 0]), r: _strikerR, m: 2.4, kind: 0, tag: 'striker');
  }

  List<Ball> get _all => [...coins.where((c) => !c.pocketed), striker];

  void _shoot(Offset dir, double power) {
    final d = dir / dir.distance;
    striker.v = d * (_maxSpeed * power.clamp(.06, 1.0));
    _droppedThisShot.clear();
    phase = CarromPhase.moving;
    aimFrom = aimTo = null;
    Sfx.play('shoot', volume: .8);
  }

  @override
  void update(double dt) {
    if (phase == CarromPhase.moving) {
      final dropped = _table.step(_all, dt, onHit: (s) {
        if (s > 12) Sfx.play('tick', volume: .5);
      });
      for (final b in dropped) {
        _droppedThisShot.add(b);
        Sfx.play('coin', volume: .7);
      }
      if (!_table.anyMoving(_all)) _resolve();
    } else if (phase == CarromPhase.computer) {
      _aiWait -= dt;
      if (_aiWait <= 0) _computerShot();
    }
  }

  void _resolve() {
    final mine = playerTurn ? 1 : 2;
    var scored = 0;
    var foul = false;
    for (final b in _droppedThisShot) {
      if (b.tag == 'striker') {
        foul = true;
      } else if (b.kind == 3) {
        if (playerTurn) {
          myScore += 3;
        } else {
          aiScore += 3;
        }
        scored++;
      } else {
        if (b.kind == 1) {
          myLeft--;
          myScore++;
        } else {
          aiLeft--;
          aiScore++;
        }
        if (b.kind == mine) scored++;
      }
    }
    // a pocketed striker is a foul: lose a point and one of your pocketed coins comes back
    striker.pocketed = false;
    if (foul) {
      if (playerTurn) {
        fouls++;
        if (myScore > 0 && myLeft < 9) {
          myScore--;
          myLeft++;
          coins.add(Ball(p: const Offset(50, 50), r: _coinR, kind: 1));
        }
      } else if (aiScore > 0 && aiLeft < 9) {
        aiScore--;
        aiLeft++;
        coins.add(Ball(p: const Offset(50, 50), r: _coinR, kind: 2));
      }
      message = playerTurn ? context.tr('Foul! The striker dropped in.', 'ফাউল! স্ট্রাইকার পকেটে পড়েছে।') : context.tr('Computer fouled.', 'কম্পিউটারের ফাউল।');
    } else {
      message = '';
    }
    if (myLeft == 0 || aiLeft == 0) {
      _finish();
      return;
    }
    if (!(scored > 0 && !foul)) playerTurn = !playerTurn;
    _nextTurn();
  }

  void _nextTurn() {
    _placeStriker(playerTurn ? strikerX : 50);
    if (playerTurn) {
      phase = CarromPhase.aiming;
    } else {
      phase = CarromPhase.computer;
      _aiWait = .9;
    }
  }

  void _finish() {
    phase = CarromPhase.over;
    newBest = BestScores.submit('carrom', finalScore);
    Sfx.play(myLeft == 0 ? 'win_big' : 'win_small');
  }

  void _computerShot() {
    var bestScore = -1e9;
    Offset? bestDir;
    var bestPower = .6;
    final mine = coins.where((c) => !c.pocketed && c.kind == 2).toList();
    final all = coins.where((c) => !c.pocketed).toList();
    for (var xi = 0; xi < 13; xi++) {
      final sx = 16.0 + xi * (68.0 / 12);
      final from = Offset(sx, _baseY[0]);
      for (final c in [...mine, ...coins.where((c) => !c.pocketed && c.kind == 3)]) {
        for (final k in _table.pockets) {
          final toPocket = k - c.p;
          final d2 = toPocket.distance;
          if (d2 < .1) continue;
          final ghost = c.p - toPocket / d2 * (c.r + _strikerR);
          final aim = ghost - from;
          final d1 = aim.distance;
          if (d1 < 1 || ghost.dy < 4 || ghost.dx < 4 || ghost.dx > _board - 4 || ghost.dy > _board - 4) continue;
          final cos = (aim.dx * toPocket.dx + aim.dy * toPocket.dy) / (d1 * d2);
          if (cos < .35) continue; // too thin a cut
          if (!pathClear(from, ghost, _strikerR, all.where((o) => o != c))) continue;
          if (!pathClear(c.p, k, c.r, all.where((o) => o != c))) continue;
          final s = -(d1 + d2) + cos * 40 + (c.kind == 3 ? 6 : 0);
          if (s > bestScore) {
            bestScore = s;
            bestDir = aim;
            bestPower = ((d1 + 1.6 * d2) * .0075 + .22).clamp(.3, 1.0);
            strikerX = sx;
          }
        }
      }
    }
    _placeStriker(strikerX);
    if (bestDir == null) {
      final t = (mine.isEmpty ? all : mine)[_rng.nextInt((mine.isEmpty ? all : mine).length)];
      _placeStriker(16 + _rng.nextDouble() * 68);
      bestDir = t.p - striker.p;
      bestPower = .5 + _rng.nextDouble() * .3;
    }
    final a = math.atan2(bestDir.dy, bestDir.dx) + (_rng.nextDouble() - .5) * .05;
    _shoot(Offset(math.cos(a), math.sin(a)), bestPower);
  }

  // ---------------------------------------------------------------- input

  void _panStart(Offset local, double scale) {
    if (phase != CarromPhase.aiming) return;
    aimFrom = striker.p;
    aimTo = local / scale;
  }

  void _panUpdate(Offset local, double scale) {
    if (phase != CarromPhase.aiming || aimFrom == null) return;
    aimTo = local / scale;
  }

  void _panEnd() {
    if (phase != CarromPhase.aiming || aimFrom == null || aimTo == null) return;
    final pull = aimFrom! - aimTo!; // the shot goes opposite to the drag
    final len = pull.distance;
    if (len < 3) {
      aimFrom = aimTo = null;
      return;
    }
    _shoot(pull, math.min(len, _maxPull) / _maxPull);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          HudChip(context.tr('You  $myScore  ($myLeft left)', 'আপনি  $myScore  ($myLeft বাকি)'), key: const ValueKey('carrom_me')),
          const SizedBox(width: 10),
          HudChip(context.tr('Computer  $aiScore  ($aiLeft left)', 'কম্পিউটার  $aiScore  ($aiLeft বাকি)'), key: const ValueKey('carrom_ai'), color: const Color(0xFFFFD27A)),
        ]),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 20,
          child: Text(
            message.isNotEmpty ? message : (phase == CarromPhase.computer ? context.tr('Computer is aiming…', 'কম্পিউটার তাক করছে…') : (phase == CarromPhase.aiming ? context.tr('Your turn', 'আপনার পালা') : '')),
            key: const ValueKey('carrom_msg'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(builder: (context, box) {
                  final scale = box.maxWidth / _board;
                  return GestureDetector(
                    key: const ValueKey('carrom_board'),
                    onPanStart: (d) => _panStart(d.localPosition, scale),
                    onPanUpdate: (d) => _panUpdate(d.localPosition, scale),
                    onPanEnd: (_) => _panEnd(),
                    child: CustomPaint(painter: _CarromPainter(this), size: Size.square(box.maxWidth)),
                  );
                }),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
          child: Row(children: [
            const Icon(Icons.swap_horiz_rounded, color: kGameGold),
            Expanded(
              child: Slider(
                key: const ValueKey('carrom_slider'),
                min: 16,
                max: 84,
                value: strikerX.clamp(16.0, 84.0),
                activeColor: kGameGold,
                onChanged: phase == CarromPhase.aiming ? (v) => setState(() => _placeStriker(v)) : null,
              ),
            ),
          ]),
        ),
      ]),
      if (phase == CarromPhase.over)
        ResultCard(
          emoji: myLeft == 0 ? '🏆' : '😔',
          title: myLeft == 0 ? context.tr('You cleared your coins!', 'আপনার সব গুটি শেষ!') : context.tr('Computer cleared its coins', 'কম্পিউটারের গুটি আগে শেষ'),
          lines: [context.tr('Score: $finalScore', 'স্কোর: $finalScore')],
          newBest: newBest,
          onAgain: () => setState(_setup),
        ),
    ]);
  }
}

class _CarromPainter extends CustomPainter {
  _CarromPainter(this.g);
  final CarromGameState g;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _board;
    canvas.save();
    canvas.scale(s);
    // frame + surface
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-2, -2, _board + 4, _board + 4), const Radius.circular(3)), Paint()..color = const Color(0xFF6B3A1E));
    canvas.drawRect(const Rect.fromLTWH(0, 0, _board, _board), Paint()..color = const Color(0xFFEFD9A7));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .45
      ..color = const Color(0xFF7A4A2A);
    canvas.drawCircle(const Offset(50, 50), 13.5, line);
    canvas.drawCircle(const Offset(50, 50), 2, Paint()..color = const Color(0xFFB5453A));
    for (final y in _baseY) {
      canvas.drawLine(Offset(16, y - 3.3), Offset(84, y - 3.3), line);
      canvas.drawLine(Offset(16, y + 3.3), Offset(84, y + 3.3), line);
      canvas.drawCircle(Offset(16, y), 3.3, line);
      canvas.drawCircle(Offset(84, y), 3.3, line);
    }
    for (final k in g._table.pockets) {
      canvas.drawCircle(k, _pocketR - .6, Paint()..color = const Color(0xFF14110F));
    }
    for (final c in g.coins) {
      if (c.pocketed) continue;
      final col = switch (c.kind) { 1 => const Color(0xFFFFFBF0), 2 => const Color(0xFF2B1F1C), _ => const Color(0xFFD9382E) };
      canvas.drawCircle(c.p + const Offset(.5, .7), c.r, Paint()..color = Colors.black26);
      canvas.drawCircle(c.p, c.r, Paint()..color = col);
      canvas.drawCircle(c.p, c.r - .3, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .35
        ..color = c.kind == 2 ? const Color(0xFF8A7A70) : const Color(0xFF9A7A50));
    }
    // striker
    final st = g.striker;
    canvas.drawCircle(st.p + const Offset(.6, .8), st.r, Paint()..color = Colors.black26);
    canvas.drawCircle(st.p, st.r, Paint()..color = const Color(0xFF2E7DD1));
    canvas.drawCircle(st.p, st.r * .62, Paint()..color = const Color(0xFFBFE0FF));
    canvas.drawCircle(st.p, st.r * .22, Paint()..color = const Color(0xFF2E7DD1));
    // aim line
    if (g.aimFrom != null && g.aimTo != null) {
      final pull = g.aimFrom! - g.aimTo!;
      if (pull.distance > 1) {
        final dir = pull / pull.distance;
        final power = math.min(pull.distance, _maxPull) / _maxPull;
        final p = Paint()
          ..color = Color.lerp(const Color(0xFFFFE27A), const Color(0xFFFF5A4A), power)!
          ..strokeWidth = .7
          ..strokeCap = StrokeCap.round;
        for (var d = st.r + 2; d < st.r + 8 + power * 34; d += 3.2) {
          canvas.drawCircle(st.p + dir * d, .55, p);
        }
        canvas.drawLine(g.aimFrom!, g.aimFrom! - pull.scale(.8, .8), p..strokeWidth = .35..color = Colors.black38);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CarromPainter old) => true;
}
