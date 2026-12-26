import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'ball_physics.dart';
import 'play_kit.dart';
import 'render3d.dart';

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

  void _panStart(Offset onBoard) {
    if (phase != CarromPhase.aiming) return;
    aimFrom = striker.p;
    aimTo = onBoard;
  }

  void _panUpdate(Offset onBoard) {
    if (phase != CarromPhase.aiming || aimFrom == null) return;
    aimTo = onBoard;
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: LayoutBuilder(builder: (context, box) {
              final cam = carromCamFor(box.biggest);
              return GestureDetector(
                key: const ValueKey('carrom_board'),
                onPanStart: (d) => _panStart(cam.unproject(d.localPosition)),
                onPanUpdate: (d) => _panUpdate(cam.unproject(d.localPosition)),
                onPanEnd: (_) => _panEnd(),
                child: RepaintBoundary(child: CustomPaint(painter: _CarromPainter(this, cam), size: box.biggest)),
              );
            }),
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

const _frameW = 5.5, _frameH = 3.4;

/// The camera used for the carrom board (public so tests can find a spot on the board).
Cam3 carromCamFor(Size size) => Cam3.fit(
      w: _board,
      h: _board,
      size: size,
      fit: const [(-_frameW, -_frameW, _frameH), (_board + _frameW, -_frameW, _frameH), (-_frameW, _board + _frameW, 0), (_board + _frameW, _board + _frameW, 0)],
      pitch: 1.1,
      distance: 2.1,
      pad: const EdgeInsets.fromLTRB(4, 6, 4, 6),
    );

class _CarromPainter extends CustomPainter {
  _CarromPainter(this.g, this.cam);
  final CarromGameState g;
  final Cam3 cam;

  static const _woodTop = Color(0xFF8A5530), _woodSide = Color(0xFF55301A), _woodDark = Color(0xFF3F2312);

  @override
  void paint(Canvas canvas, Size size) {
    // soft shadow on the table the board stands on
    boardShadow(canvas, cam, -_frameW, -_frameW, _board + _frameW, _board + _frameW, spread: 5);
    // the frame parts behind and beside the playing surface
    cam.box(canvas, -_frameW, -_frameW, _board + _frameW, 0, 0, _frameH, top: _woodTop, side: _woodSide, sideDark: _woodDark);
    cam.box(canvas, -_frameW, 0, 0, _board, 0, _frameH, top: _woodTop, side: _woodSide, sideDark: _woodDark);
    cam.box(canvas, _board, 0, _board + _frameW, _board, 0, _frameH, top: _woodTop, side: _woodSide, sideDark: _woodDark);
    // playing surface
    final surface = cam.quad(0, 0, _board, _board);
    canvas.drawPath(surface, Paint()..color = const Color(0xFFEFD9A7));
    canvas.drawPath(
      surface,
      Paint()..shader = const RadialGradient(center: Alignment(-.2, -.3), radius: 1.1, colors: [Color(0x33FFFFFF), Color(0x00FFFFFF), Color(0x22000000)], stops: [0, .55, 1]).createShader(surface.getBounds()),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xFF7A4A2A);
    canvas.drawOval(cam.ellipse(50, 50, 13.5), line);
    canvas.drawOval(cam.ellipse(50, 50, 10.5), line..strokeWidth = .7);
    final centre = cam.ellipse(50, 50, 2);
    canvas.drawOval(centre, Paint()..color = const Color(0xFFB5453A));
    for (final y in _baseY) {
      canvas.drawLine(cam.project(16, y - 3.3), cam.project(84, y - 3.3), line..strokeWidth = 1.1);
      canvas.drawLine(cam.project(16, y + 3.3), cam.project(84, y + 3.3), line);
      for (final x in const [16.0, 84.0]) {
        canvas.drawOval(cam.ellipse(x, y, 3.3), line);
        canvas.drawOval(cam.ellipse(x, y, 2.2), Paint()..color = const Color(0xFFB5453A));
      }
    }
    // corner arrows
    for (final (x, y, dx, dy) in const [(9.0, 9.0, 1.0, 1.0), (91.0, 9.0, -1.0, 1.0), (9.0, 91.0, 1.0, -1.0), (91.0, 91.0, -1.0, -1.0)]) {
      canvas.drawLine(cam.project(x, y), cam.project(x + dx * 11, y + dy * 11), line..strokeWidth = .9);
      canvas.drawOval(cam.ellipse(x + dx * 14.5, y + dy * 14.5, 3.4), line..strokeWidth = .9);
    }
    // pockets
    for (final k in g._table.pockets) {
      final e = cam.ellipse(k.dx, k.dy, _pocketR);
      canvas.drawOval(e, Paint()..shader = const RadialGradient(colors: [Color(0xFF050403), Color(0xFF0E0B09), Color(0xFF5A3A22)], stops: [0, .78, 1]).createShader(e));
      canvas.drawOval(e, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF3A2312));
    }
    // coins and striker, far ones first so near ones overlap them
    final items = <Ball>[...g.coins.where((c) => !c.pocketed), g.striker]..sort((a, b) => a.p.dy.compareTo(b.p.dy));
    for (final c in items) {
      final isStriker = identical(c, g.striker);
      softShadow(canvas, cam, c.p.dx, c.p.dy, c.r, alpha: .4, shift: const Offset(.35, .3));
      if (isStriker) {
        paintDisc(canvas, cam, c.p.dx, c.p.dy, c.r, 1.2, top: const Color(0xFF2E7DD1), side: const Color(0xFF1B4F8A), ring: const Color(0xFFBFE0FF));
        final dot = cam.ellipse(c.p.dx, c.p.dy, c.r * .24, 1.2);
        canvas.drawOval(dot, Paint()..color = const Color(0xFFBFE0FF));
        continue;
      }
      switch (c.kind) {
        case 1:
          paintDisc(canvas, cam, c.p.dx, c.p.dy, c.r, .95, top: const Color(0xFFFBF4E2), side: const Color(0xFFCDBF9C), ring: const Color(0x88B59A6A));
        case 2:
          paintDisc(canvas, cam, c.p.dx, c.p.dy, c.r, .95, top: const Color(0xFF3A2C28), side: const Color(0xFF120D0B), ring: const Color(0x88B8A290));
        default:
          paintDisc(canvas, cam, c.p.dx, c.p.dy, c.r, .95, top: const Color(0xFFDE3B30), side: const Color(0xFF8E1F18), ring: const Color(0x88FFC9A0));
      }
    }
    // aim line
    final st = g.striker;
    if (g.aimFrom != null && g.aimTo != null) {
      final pull = g.aimFrom! - g.aimTo!;
      if (pull.distance > 1) {
        final dir = pull / pull.distance;
        final power = math.min(pull.distance, _maxPull) / _maxPull;
        final col = Color.lerp(const Color(0xFFFFE27A), const Color(0xFFFF5A4A), power)!;
        for (var d = st.r + 2; d < st.r + 8 + power * 34; d += 3.2) {
          final at = st.p + dir * d;
          final e = cam.ellipse(at.dx, at.dy, .75, 1.2);
          canvas.drawOval(e, Paint()..color = col);
        }
        canvas.drawLine(cam.project(g.aimFrom!.dx, g.aimFrom!.dy, 1.2), cam.project(g.aimFrom!.dx - pull.dx * .8, g.aimFrom!.dy - pull.dy * .8, 1.2), Paint()
          ..color = Colors.black38
          ..strokeWidth = 1.5);
      }
    }
    // the near frame is in front of everything
    cam.box(canvas, -_frameW, _board, _board + _frameW, _board + _frameW, 0, _frameH, top: _woodTop, side: _woodSide, sideDark: _woodDark);
    // inner bevel highlight
    canvas.drawPath(cam.quad(-.2, -.2, _board + .2, _board + .2, _frameH), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x44FFD9A0));
  }

  @override
  bool shouldRepaint(_CarromPainter old) => true;
}
