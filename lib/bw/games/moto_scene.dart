import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'mesh3d.dart';
import 'moto_game.dart';
import 'play_kit.dart' show clampd;
import 'render3d.dart' show darken, lighten;


const _halfRoad = 5.4, _halfShoulder = 7.0, _railX = 7.35;

// ---------------------------------------------------------------------------------------------------------------------
// The road: bends and hills are functions of the distance driven, so the world is endless and always the same.
// ---------------------------------------------------------------------------------------------------------------------
double _lat(double d) => 20 * math.sin(d * .0098 + .6) + 2.6 * math.sin(d * .0273 + 1.9);
double _latD(double d) => 20 * .0098 * math.cos(d * .0098 + .6) + 2.6 * .0273 * math.cos(d * .0273 + 1.9);
double _hill(double d) => 8 * math.sin(d * .0112 + 2.0) + 2.5 * math.sin(d * .0299 + .4);

double _hash(int n, [int k = 0]) {
  var x = n * 7919 + k * 104729 + 12345;
  x = ((x ^ (x >> 5)) * 69069) & 0x7fffffff;
  x = ((x ^ (x >> 7)) * 69069) & 0x7fffffff;
  x ^= x >> 11;
  return (x & 0xffff) / 65536.0;
}

double _smooth(double a, double b, double x) {
  final t = clampd((x - a) / (b - a), 0, 1);
  return t * t * (3 - 2 * t);
}

double _fogK(double z) => 1 - math.exp(-math.max(0, z) / 180);

// ---------------------------------------------------------------------------------------------------------------------
// Moods: the scenery drifts from green countryside through a desert sunset to a snowy mountain dawn.
// ---------------------------------------------------------------------------------------------------------------------
class MotoTheme {
  const MotoTheme({
    required this.top,
    required this.mid,
    required this.low,
    required this.fog,
    required this.gA,
    required this.gB,
    required this.mFar,
    required this.mMid,
    required this.mNear,
    required this.hillA,
    required this.hillB,
    required this.sun,
    required this.snow,
    required this.mesa,
    required this.sunH,
  });
  final Color top, mid, low, fog, gA, gB, mFar, mMid, mNear, hillA, hillB, sun;
  final double snow, mesa, sunH;

  static MotoTheme lerp(MotoTheme a, MotoTheme b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    double d(double x, double y) => x + (y - x) * t;
    return MotoTheme(
      top: c(a.top, b.top),
      mid: c(a.mid, b.mid),
      low: c(a.low, b.low),
      fog: c(a.fog, b.fog),
      gA: c(a.gA, b.gA),
      gB: c(a.gB, b.gB),
      mFar: c(a.mFar, b.mFar),
      mMid: c(a.mMid, b.mMid),
      mNear: c(a.mNear, b.mNear),
      hillA: c(a.hillA, b.hillA),
      hillB: c(a.hillB, b.hillB),
      sun: c(a.sun, b.sun),
      snow: d(a.snow, b.snow),
      mesa: d(a.mesa, b.mesa),
      sunH: d(a.sunH, b.sunH),
    );
  }
}

const _themes = [
  MotoTheme(
    top: Color(0xFF2B78D6),
    mid: Color(0xFF69B2EE),
    low: Color(0xFFD3EAF8),
    fog: Color(0xFFC3DFF1),
    gA: Color(0xFF4F9E3C),
    gB: Color(0xFF489636),
    mFar: Color(0xFF8DA8C8),
    mMid: Color(0xFF6E8DB0),
    mNear: Color(0xFF4F7360),
    hillA: Color(0xFF5FAE48),
    hillB: Color(0xFF3F8B35),
    sun: Color(0xFFFFF3C4),
    snow: .65,
    mesa: 0,
    sunH: .62,
  ),
  MotoTheme(
    top: Color(0xFF4A3A86),
    mid: Color(0xFFE0705C),
    low: Color(0xFFFFC77C),
    fog: Color(0xFFF2B889),
    gA: Color(0xFFDDA45E),
    gB: Color(0xFFD39A55),
    mFar: Color(0xFFB8708A),
    mMid: Color(0xFFA25D5C),
    mNear: Color(0xFF8C4C40),
    hillA: Color(0xFFCB8F55),
    hillB: Color(0xFFB57A47),
    sun: Color(0xFFFFE3A1),
    snow: 0,
    mesa: .95,
    sunH: .1,
  ),
  MotoTheme(
    top: Color(0xFF23396C),
    mid: Color(0xFF7088BA),
    low: Color(0xFFF4CDC3),
    fog: Color(0xFFCAD3E7),
    gA: Color(0xFFEAF0F7),
    gB: Color(0xFFDEE7F1),
    mFar: Color(0xFF9CACD0),
    mMid: Color(0xFF8093B9),
    mNear: Color(0xFF627699),
    hillA: Color(0xFFF2F6FB),
    hillB: Color(0xFFCCD7E7),
    sun: Color(0xFFFFE8D6),
    snow: 1,
    mesa: 0,
    sunH: .2,
  ),
];

const _stage = 650.0; // metres per mood

int _themeIndex(double d) => (d / _stage).floor() % 3;

/// The scenery colours at [d] metres from the start (the cockpit's mirrors use them too).
MotoTheme motoThemeAt(double d) => _themeAt(d);

MotoTheme _themeAt(double d) {
  final p = d / _stage;
  final i = p.floor();
  final f = p - i;
  final a = _themes[i % 3], b = _themes[(i + 1) % 3];
  return MotoTheme.lerp(a, b, _smooth(.8, 1, f));
}

// ---------------------------------------------------------------------------------------------------------------------
// Camera, lighting
// ---------------------------------------------------------------------------------------------------------------------
class MotoCam {
  MotoCam(this.w, this.f, this.hy, this.camX, this.camY, this.back);
  final double w, f, hy, camX, camY, back;
  double scale(double z) => f / math.max(.3, z + back);
  Offset p(double x, double y, double z) {
    final s = scale(z);
    return Offset(w / 2 + (x - camX) * s, hy + (camY - y) * s);
  }
}

const _sunDir = V3(-.34, .8, -.5);
V3 get _l => _sunDir.unit;

class _PF {
  _PF(this.f, this.v, this.n, this.c, this.d);
  final Face f;
  final List<V3> v;
  final V3 n, c;
  final double d;
}

class _Item {
  _Item(this.z, this.draw);
  final double z;
  final void Function(Canvas) draw;
}

class _S {
  _S(this.z, this.da, this.ox, this.oy, this.s, this.sy, this.sx);
  final double z, da, ox, oy, s, sy, sx;
  double clip = 0;
}

final Map<int, Mesh> _meshes = {};
Mesh _meshFor(MotoObj o) {
  final key = o.kind * 1000 + o.variant * 100 + o.color.toARGB32() % 97;
  return _meshes[key] ??= o.kind == 1
      ? truckMesh(o.variant, o.color)
      : o.kind == 3
          ? bikeMesh()
          : carMesh(o.variant, o.color);
}

TextPainter? _kingText;

TextPainter _king() => _kingText ??= (TextPainter(
  text: const TextSpan(text: 'OLIMPIN', style: TextStyle(color: Color(0xFFFFD66B), fontSize: 100, fontWeight: FontWeight.w900, letterSpacing: 8)),
  textDirection: TextDirection.ltr,
)..layout());

// ---------------------------------------------------------------------------------------------------------------------
// The painter
// ---------------------------------------------------------------------------------------------------------------------
class MotoScenePainter extends CustomPainter {
  MotoScenePainter(this.g);
  final MotoGameState g;

  late MotoTheme th;
  late MotoCam cam;
  late double D, w, h;
  late Canvas cv;

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;

  Color fg(Color c, double z) => Color.lerp(c, th.fog, _fogK(z))!;

  @override
  void paint(Canvas canvas, Size size) {
    cv = canvas;
    w = size.width;
    h = size.height;
    D = g.distM;
    th = _themeAt(D);
    // First-person camera: the rider's eyes, 1.3 m above the road. Speed widens the view, braking dips the nose, a crash rolls the world.
    final spK = g.spK;
    final f = w * (1.0 - .12 * spK);
    const back = 1.1, camH = 1.5;
    final crashK = g.crashed ? math.min(1.0, g.crashT * 1.6) : 0.0;
    var hy = h * .41 + g.brakeK * h * .02 + crashK * h * .12;
    var camX = g.px;
    final shk = g.shake;
    hy += math.sin(g.time * 53) * (shk * 4 + spK * .9);
    camX += math.sin(g.time * 41) * (shk * .05 + spK * .006);
    cam = MotoCam(w, f, hy, camX, camH, back);
    final roll = g.lean * .05 - crashK * 1.1 * (g.lean >= 0 ? 1 : -1) + math.sin(g.time * 33) * shk * .012;
    canvas.save();
    canvas.translate(w / 2, h * .55);
    canvas.rotate(roll);
    canvas.scale(1 + crashK * .1 + .035);
    canvas.translate(-w / 2, -h * .55);

    final heading = math.atan(_latD(D));
    final shift = -f * heading;
    _sky(shift);
    _mountains(shift);
    _hills(shift);
    // ground under everything
    canvas.drawRect(Rect.fromLTRB(0, hy, w, h), Paint()..color = th.gA);
    final haze = Paint()..shader = ui.Gradient.linear(Offset(0, hy - 6), Offset(0, hy + 55), [th.fog.withValues(alpha: .0), th.fog, th.fog.withValues(alpha: 0)], [0, .16, 1]);
    canvas.drawRect(Rect.fromLTRB(0, hy - 6, w, hy + 55), haze);

    final samples = _samples();
    _road(samples);

    final items = <_Item>[];
    _scenery(items, samples);
    _traffic(items);
    items.sort((a, b) => b.z.compareTo(a.z));
    for (final it in items) {
      final clip = _clipAt(samples, it.z);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 0, w, math.min(h, clip + 1)));
      it.draw(canvas);
      canvas.restore();
    }
    canvas.restore();
    _effects(spK);
  }

  // ------------------------------------------------------------------------------------------------ sky
  void _sky(double shift) {
    final hy = cam.hy;
    cv.drawRect(Rect.fromLTRB(0, 0, w, hy + 2), Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, hy), [th.top, th.mid, th.low], [0, .58, 1]));
    // sun with a wide glow
    final sc = Offset(w * .7 + shift, hy - th.sunH * hy * .9 - 10);
    cv.drawCircle(sc, w * .7, Paint()..shader = ui.Gradient.radial(sc, w * .7, [th.sun.withValues(alpha: .55), th.sun.withValues(alpha: .18), th.sun.withValues(alpha: 0)], [0, .25, 1]));
    cv.drawCircle(sc, 20 + 12 * (1 - th.sunH), Paint()..color = th.sun);
    // clouds
    for (var i = 0; i < 7; i++) {
      final u = _hash(i, 3), v = _hash(i, 5), sz = .6 + _hash(i, 7) * .9;
      final span = w * 1.7;
      final x = ((u * span - g.time * (5 + i * 1.6) + shift * .6) % span + span) % span - w * .35;
      final y = hy * (.12 + v * .52);
      final r = (14 + 22 * sz) * (w / 390);
      _cloud(Offset(x, y), r, i);
    }
    // a few birds
    final bp = Paint()
      ..color = const Color(0xCC1B2432)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final x = ((_hash(i, 21) * w * 1.4 + g.time * (14 + i * 3) + shift * .5) % (w * 1.4)) - w * .2;
      final y = hy * (.25 + _hash(i, 23) * .3) + math.sin(g.time * .9 + i) * 5;
      final flap = math.sin(g.time * 7 + i * 2) * 3.2;
      final p = Path()
        ..moveTo(x - 7, y - flap)
        ..quadraticBezierTo(x - 3, y - 3 + flap * .3, x, y)
        ..quadraticBezierTo(x + 3, y - 3 + flap * .3, x + 7, y - flap);
      cv.drawPath(p, bp);
    }
  }

  void _cloud(Offset c, double r, int i) {
    final base = Color.lerp(const Color(0xFFFFFFFF), th.low, .3)!;
    final shade = Color.lerp(base, th.mid, .45)!;
    final puffs = [(-1.4, .1, .7), (-.6, -.25, 1.0), (.3, -.35, 1.15), (1.2, -.1, .85), (1.9, .12, .6), (0.0, .15, .9)];
    for (final p in puffs) {
      cv.drawCircle(c + Offset(p.$1 * r * .9, p.$2 * r + r * .18), r * p.$3 * .92, Paint()..color = shade.withValues(alpha: .55));
    }
    for (final p in puffs) {
      cv.drawCircle(c + Offset(p.$1 * r * .9, p.$2 * r), r * p.$3 * .9, Paint()..color = base.withValues(alpha: .93));
    }
    for (final p in puffs.sublist(1, 4)) {
      cv.drawCircle(c + Offset(p.$1 * r * .9 - r * .15, p.$2 * r - r * .22), r * p.$3 * .5, Paint()..color = Colors.white.withValues(alpha: .55));
    }
  }

  double _peak(double u, double fr, double ph) {
    final a = 1 - math.sin(u * fr + ph).abs();
    final b = 1 - math.sin(u * fr * 2.31 + ph * 1.7).abs();
    final c = 1 - math.sin(u * fr * 5.3 + ph * .4).abs();
    return .55 * a * a + .3 * b + .15 * c;
  }

  void _mountains(double shift) {
    final hy = cam.hy;
    final layers = [
      (amp: hy * .5, fr: .0052, ph: 1.3, par: 1.0, col: th.mFar, fogK: .5, snow: th.snow),
      (amp: hy * .36, fr: .0074, ph: 4.1, par: .92, col: th.mMid, fogK: .3, snow: th.snow * .55),
      (amp: hy * .22, fr: .0105, ph: 7.7, par: .84, col: th.mNear, fogK: .12, snow: th.snow * .2),
    ];
    for (final l in layers) {
      final path = Path()..moveTo(-10, hy + 3);
      for (var x = -10.0; x <= w + 12; x += 6) {
        var v = _peak(x - shift * l.par, l.fr, l.ph);
        if (th.mesa > 0) v = ui.lerpDouble(v, math.min(v, .5) + math.max(0, v - .5) * .08, th.mesa)!;
        path.lineTo(x, hy + 3 - l.amp * v);
      }
      path
        ..lineTo(w + 12, hy + 3)
        ..close();
      final rock = Color.lerp(l.col, th.fog, l.fogK * .4)!;
      final snowTop = Color.lerp(lighten(rock, .25), Colors.white, l.snow)!;
      final bottom = Color.lerp(l.col, th.fog, l.fogK + .35)!;
      cv.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, hy - l.amp), Offset(0, hy + 3), [snowTop, snowTop, rock, bottom], [0, .2 + .06 * l.snow, .3 + .06 * l.snow, 1]),
      );
    }
  }

  void _hills(double shift) {
    final hy = cam.hy;
    for (var k = 0; k < 2; k++) {
      final path = Path()..moveTo(-10, hy + 4);
      final par = .78 - k * .1;
      for (var x = -10.0; x <= w + 12; x += 8) {
        final u = x - shift * par + k * 190;
        final y = hy + 3 - ((k == 0 ? 20 : 11) + (k == 0 ? 13 : 7) * math.sin(u * .013 + 1 + k) + (k == 0 ? 7 : 4) * math.sin(u * .037 + 2));
        path.lineTo(x, y);
      }
      path
        ..lineTo(w + 12, hy + 4)
        ..close();
      final top = k == 0 ? th.hillA : Color.lerp(th.hillA, th.hillB, .55)!;
      cv.drawPath(path, Paint()..shader = ui.Gradient.linear(Offset(0, hy - 30), Offset(0, hy + 4), [Color.lerp(top, th.fog, .25 + k * .1)!, Color.lerp(th.hillB, th.fog, .5)!]));
    }
  }

  // ------------------------------------------------------------------------------------------------ road
  List<_S> _samples() {
    final out = <_S>[];
    final lat0 = _lat(D), latd0 = _latD(D), hill0 = _hill(D);
    {
      final z0 = -cam.back + .32; // right under the rider's front wheel: the road reaches the bottom of the screen
      final p0 = cam.p(_lat(D + z0) - lat0 - latd0 * z0, _hill(D + z0) - hill0, z0);
      out.add(_S(z0, D + z0, _lat(D + z0) - lat0 - latd0 * z0, _hill(D + z0) - hill0, cam.scale(z0), p0.dy, p0.dx));
    }
    var da = ((D - cam.back + 1.0) / 2).ceil() * 2.0;
    while (true) {
      final z = da - D;
      final ox = _lat(da) - lat0 - latd0 * z;
      final oy = _hill(da) - hill0;
      final p = cam.p(ox, oy, z);
      out.add(_S(z, da, ox, oy, cam.scale(z), p.dy, p.dx));
      if (z > 235) break;
      final step = z < 30 ? 2.0 : z < 90 ? 4.0 : 8.0;
      da = ((da / step).floor() + 1) * step;
    }
    var m = double.infinity;
    for (final s in out) {
      m = math.min(m, s.sy);
      s.clip = m;
    }
    return out;
  }

  double _clipAt(List<_S> s, double z) {
    var i = 0;
    while (i + 1 < s.length && s[i + 1].z <= z) {
      i++;
    }
    return s[i].clip;
  }

  void _quad(Offset a, Offset b, Offset c, Offset d, Color col) {
    final p = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy)
      ..lineTo(c.dx, c.dy)
      ..lineTo(d.dx, d.dy)
      ..close();
    cv.drawPath(p, Paint()..color = col);
    cv.drawPath(
      p,
      Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _road(List<_S> s) {
    const asphalt = Color(0xFF3B3E46), asphalt2 = Color(0xFF40444C), gravel = Color(0xFF8E8B81);
    for (var i = s.length - 2; i >= 0; i--) {
      final n = s[i], f = s[i + 1];
      if (f.sy >= n.sy - .2) continue; // behind a crest
      final z = f.z;
      final band = (n.da / 8).floor().isEven;
      final up = 1.0; // overlap the farther strip a little so no seams show
      Offset pt(_S q, double x, [double dy = 0]) => Offset(q.sx + x * q.s, q.sy + dy);
      // grass / sand / snow band across the whole screen
      _quad(Offset(0, n.sy), Offset(w, n.sy), Offset(w, f.sy - up), Offset(0, f.sy - up), fg(band ? th.gA : th.gB, z));
      // shoulder + road
      _quad(pt(n, -_halfShoulder), pt(n, _halfShoulder), pt(f, _halfShoulder, -up), pt(f, -_halfShoulder, -up), fg(gravel, z));
      _quad(pt(n, -_halfRoad), pt(n, _halfRoad), pt(f, _halfRoad, -up), pt(f, -_halfRoad, -up), fg(band ? asphalt : asphalt2, z));
      // edge lines (left yellow, right white)
      _quad(pt(n, -_halfRoad + .1), pt(n, -_halfRoad + .32), pt(f, -_halfRoad + .32, -up), pt(f, -_halfRoad + .1, -up), fg(const Color(0xFFE9B72A), z));
      _quad(pt(n, _halfRoad - .32), pt(n, _halfRoad - .1), pt(f, _halfRoad - .1, -up), pt(f, _halfRoad - .32, -up), fg(const Color(0xFFEDEDED), z));
      // guard rails: a silver strip on two posts' height
      for (final sd in const [-1.0, 1.0]) {
        final x = sd * _railX;
        Offset rp(_S q, double y) {
          final pp = cam.p(q.ox + x, q.oy + y, q.z);
          return pp;
        }

        final c1 = fg(band ? const Color(0xFFC8CDD4) : const Color(0xFFAEB4BC), z);
        _quad(rp(n, .5), rp(n, .86), rp(f, .86), rp(f, .5), c1);
        _quad(rp(n, .86), rp(n, .92), rp(f, .92), rp(f, .86), fg(const Color(0xFFEFF2F5), z));
      }
    }
    if (!g.lowQuality) _roadDetail(s);
    // dashed lane lines, on absolute 12 m beats so they flow smoothly
    final k0 = ((D - cam.back) / 12).floor() - 1;
    final lat0 = _lat(D), latd0 = _latD(D), hill0 = _hill(D);
    for (var k = k0 + 30; k >= k0; k--) {
      final d0 = k * 12.0, d1 = d0 + 4.6;
      final z0 = d0 - D, z1 = d1 - D;
      if (z0 > 230 || z1 < -cam.back + 1.2) continue;
      final zz0 = math.max(z0, -cam.back + 1.3);
      final dz0 = D + zz0;
      Offset gp(double x, double d, double zz) => cam.p(x + _lat(d) - lat0 - latd0 * zz, _hill(d) - hill0, zz);
      final clip = _clipAt(s, z1);
      final pa = gp(-1.82, dz0, zz0);
      if (pa.dy > clip + 3 && z0 > 6) continue;
      for (final bx in const [-1.82, 1.82]) {
        _quad(gp(bx - .08, dz0, zz0), gp(bx + .08, dz0, zz0), gp(bx + .08, d1, z1), gp(bx - .08, d1, z1), fg(const Color(0xFFEFEFEF), z1));
      }
    }
  }

  /// Tyre tracks, joints and patches on the asphalt: they are what makes speed visible close to the bike.
  void _roadDetail(List<_S> s) {
    // two worn tracks in every lane, each one a single long shape
    final track = Paint()..color = const Color(0x2A000000);
    for (final lc in const [-3.6, 0.0, 3.6]) {
      for (final tx in const [-.85, .85]) {
        final left = <Offset>[], right = <Offset>[];
        for (final q in s) {
          if (q.z > 140) break;
          left.add(Offset(q.sx + (lc + tx - .3) * q.s, q.sy));
          right.add(Offset(q.sx + (lc + tx + .3) * q.s, q.sy));
        }
        if (left.length < 2) continue;
        final path = Path()..moveTo(left.first.dx, left.first.dy);
        for (final o in left.skip(1)) {
          path.lineTo(o.dx, o.dy);
        }
        for (final o in right.reversed) {
          path.lineTo(o.dx, o.dy);
        }
        cv.drawPath(path..close(), track);
      }
    }
    final lat0 = _lat(D), latd0 = _latD(D), hill0 = _hill(D);
    Offset gp(double x, double d, double zz) => cam.p(x + _lat(d) - lat0 - latd0 * zz, _hill(d) - hill0, zz);
    final k0 = ((D - cam.back) / 5).floor();
    for (var k = k0 + 24; k >= k0; k--) {
      final d0 = k * 5.0, z0 = d0 - D;
      if (z0 < -cam.back + 1.2 || z0 > 120) continue;
      final dz = math.max(.25, .22 + z0 * .004);
      final fade = 1 - z0 / 120;
      // a dark tar joint across the road every 5 m
      if (k % 3 == 0) {
        final p1 = gp(-5.3, d0, z0), p2 = gp(5.3, d0, z0), p3 = gp(5.3, d0 + dz, z0 + dz), p4 = gp(-5.3, d0 + dz, z0 + dz);
        cv.drawPath(Path()..moveTo(p1.dx, p1.dy)..lineTo(p2.dx, p2.dy)..lineTo(p3.dx, p3.dy)..lineTo(p4.dx, p4.dy)..close(), Paint()..color = Color.fromARGB((60 * fade).round(), 0, 0, 0));
      }
      // a patch of newer or older asphalt now and then
      final h1 = _hash(k, 41);
      if (h1 < .35) {
        final cx = (_hash(k, 42) - .5) * 9, len = 2.4 + _hash(k, 43) * 2.0, wd = .9 + _hash(k, 44) * 1.1;
        final light = _hash(k, 45) < .5;
        final p1 = gp(cx - wd, d0, z0), p2 = gp(cx + wd, d0, z0), p3 = gp(cx + wd, d0 + len, z0 + len), p4 = gp(cx - wd, d0 + len, z0 + len);
        cv.drawPath(Path()..moveTo(p1.dx, p1.dy)..lineTo(p2.dx, p2.dy)..lineTo(p3.dx, p3.dy)..lineTo(p4.dx, p4.dy)..close(), Paint()..color = (light ? Colors.white : Colors.black).withValues(alpha: .07 * fade + .02));
      }
    }
  }

  // ------------------------------------------------------------------------------------------------ scenery
  void _scenery(List<_Item> items, List<_S> samples) {
    final lat0 = _lat(D), latd0 = _latD(D), hill0 = _hill(D);
    double offAt(double z) => _lat(D + z) - lat0 - latd0 * z;
    double hillAt(double z) => _hill(D + z) - hill0;
    final first = ((D - cam.back) / 12).floor();
    for (var slot = first + 20; slot >= first; slot--) {
      final da = slot * 12.0;
      final z = da - D;
      if (z < -cam.back + 1.5 || z > (g.lowQuality ? 150 : 232)) continue;
      final kind = _themeIndex(da);
      for (final side in const [-1.0, 1.0]) {
        final id = slot * 2 + (side > 0 ? 1 : 0);
        final r1 = _hash(id, 1), r2 = _hash(id, 2), r3 = _hash(id, 3), r4 = _hash(id, 4);
        // two depths: a thin row near the road and woods further out
        final xs = <double>[];
        if (r1 < .72) xs.add(9 + r2 * 9);
        if (r3 < .75) xs.add(20 + r4 * 30);
        if (r1 > .3 && r3 < .4) xs.add(34 + r2 * 40);
        for (var j = 0; j < xs.length; j++) {
          final x = side * xs[j] + offAt(z);
          final y = hillAt(z);
          final seed = _hash(id, 10 + j);
          items.add(_Item(z + j * .01, (c) => _prop(kind, x, y, z, seed, xs[j])));
        }
        // flowers / grass tufts close to the road
        if (kind == 0 && z < 70 && _hash(id, 31) < .5) {
          final fx = side * (7.9 + _hash(id, 32) * 2.4) + offAt(z);
          final y = hillAt(z);
          items.add(_Item(z - .02, (c) => _flowers(fx, y, z, id)));
        }
      }
      // white delineator posts with an orange reflector close to the road edge: the nearest things to rush past the rider
      if (z < 110) {
        for (var q = 0; q < 2; q++) {
          final dq = da + q * 6.0, zq = dq - D;
          if (zq < -cam.back + 1.5) continue;
          for (final sd in const [-1.0, 1.0]) {
            final x = sd * 6.2 + offAt(zq), y = hillAt(zq);
            items.add(_Item(zq - .06, (c) => _delineator(x, y, zq)));
          }
        }
      }
      // posts of the guard rail
      if (z < 150) {
        for (var q = 0; q < 3; q++) {
          final dq = da + q * 4.0, zq = dq - D;
          if (zq < -cam.back + 1.5) continue;
          for (final sd in const [-1.0, 1.0]) {
            final x = sd * _railX + offAt(zq), y = hillAt(zq);
            items.add(_Item(zq - .05, (c) => _post(x, y, zq)));
          }
        }
      }
      // telegraph poles every 48 m
      if (slot % 4 == 0) {
        final x = (slot ~/ 4).isEven ? 9.2 : -9.2;
        final ox = x + offAt(z), oy = hillAt(z);
        final zn = z + 48;
        final xn = x + offAt(zn), yn = hillAt(zn);
        items.add(_Item(z + .03, (c) => _pole(ox, oy, z, xn, yn, zn)));
      }
      // an advertising board now and then
      if (slot % 30 == 7) {
        final sd = (slot ~/ 30).isEven ? 1.0 : -1.0;
        final x = sd * 13.5 + offAt(z), y = hillAt(z);
        items.add(_Item(z + .05, (c) => _billboard(x, y, z, sd)));
      }
    }
  }

  void _prop(int kind, double x, double y, double z, double seed, double lateral) {
    final s = cam.scale(z);
    final b = cam.p(x, y, z);
    if (b.dx < -s * 14 || b.dx > w + s * 14) return;
    final far = z > 95;
    final hs = .8 + seed * .7;
    switch (kind) {
      case 0:
        if (seed < .45) {
          _pine(b, s, hs, z, far, snow: false, seed: seed);
        } else if (seed < .88) {
          _roundTree(b, s, hs, z, far, seed);
        } else {
          _bush(b, s, 1.1 * hs, z, const Color(0xFF3F8A33), const Color(0xFF63B552));
        }
      case 1:
        if (seed < .4) {
          _cactus(b, s, hs, z, far);
        } else if (seed < .78) {
          _rock(b, s, hs * 1.3, z, seed, const Color(0xFFB07652), const Color(0xFF7D4B36));
        } else {
          _bush(b, s, hs, z, const Color(0xFF8B8442), const Color(0xFFB0A65A));
        }
      default:
        if (seed < .7) {
          _pine(b, s, hs * 1.15, z, far, snow: true, seed: seed);
        } else {
          _rock(b, s, hs * 1.2, z, seed, const Color(0xFF8A94A8), const Color(0xFF566075), snow: true);
        }
    }
  }

  void _pine(Offset b, double s, double hs, double z, bool far, {required bool snow, required double seed}) {
    cv.drawOval(Rect.fromCenter(center: b + Offset(s * 1.1 * hs, 0), width: 3.4 * hs * s, height: math.max(1.5, .9 * hs * s)), Paint()..color = Colors.black.withValues(alpha: .22 * (1 - _fogK(z))));
    final lit = fg(snow ? const Color(0xFF3C7E68) : Color.lerp(const Color(0xFF3F9446), const Color(0xFF2F7F3B), seed)!, z);
    final dark = fg(snow ? const Color(0xFF244E49) : const Color(0xFF1F5E2B), z);
    cv.drawRect(Rect.fromLTRB(b.dx - .22 * hs * s, b.dy - 1.4 * hs * s, b.dx + .22 * hs * s, b.dy), Paint()..color = fg(const Color(0xFF5A3A24), z));
    final tiers = far ? 3 : 4;
    for (var t = 0; t < tiers; t++) {
      final yb = 1.0 + t * 1.35, yt = yb + 2.2 - t * .1, hw = (1.75 - t * .38) * hs;
      final base = Offset(b.dx, b.dy - yb * hs * s), top = Offset(b.dx, b.dy - yt * hs * s);
      cv.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(base.dx - hw * s, base.dy)
          ..lineTo(base.dx, base.dy + .15 * s)
          ..close(),
        Paint()..color = lit,
      );
      cv.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(base.dx + hw * s, base.dy)
          ..lineTo(base.dx, base.dy + .15 * s)
          ..close(),
        Paint()..color = dark,
      );
      if (snow) {
        cv.drawPath(
          Path()
            ..moveTo(top.dx, top.dy)
            ..lineTo(top.dx - hw * .55 * s, top.dy + (yt - yb) * .5 * hs * s)
            ..lineTo(top.dx + hw * .3 * s, top.dy + (yt - yb) * .4 * hs * s)
            ..close(),
          Paint()..color = fg(const Color(0xFFF4F8FC), z),
        );
      }
    }
  }

  void _roundTree(Offset b, double s, double hs, double z, bool far, double seed) {
    cv.drawOval(Rect.fromCenter(center: b + Offset(s * 1.2 * hs, 0), width: 4.2 * hs * s, height: math.max(1.5, 1.0 * hs * s)), Paint()..color = Colors.black.withValues(alpha: .22 * (1 - _fogK(z))));
    final trunkH = 2.0 * hs;
    cv.drawRect(Rect.fromLTRB(b.dx - .2 * hs * s, b.dy - trunkH * s, b.dx + .2 * hs * s, b.dy), Paint()..color = fg(const Color(0xFF6A4528), z));
    final tones = [const Color(0xFF3E8F3A), const Color(0xFF4EA346), const Color(0xFF36803A), const Color(0xFF5FA83E)];
    final base = tones[(seed * 40).floor() % tones.length];
    final c = Offset(b.dx, b.dy - (trunkH + 1.5 * hs) * s);
    final r = 2.2 * hs * s;
    cv.drawCircle(c + Offset(r * .25, r * .2), r * .95, Paint()..color = fg(darken(base, .38), z));
    cv.drawCircle(c, r, Paint()..color = fg(darken(base, .15), z));
    if (!far) {
      cv.drawCircle(c + Offset(-r * .22, -r * .28), r * .72, Paint()..color = fg(base, z));
      cv.drawCircle(c + Offset(-r * .38, -r * .45), r * .38, Paint()..color = fg(lighten(base, .3), z));
      cv.drawCircle(c + Offset(r * .55, r * .05), r * .38, Paint()..color = fg(darken(base, .22), z));
    } else {
      cv.drawCircle(c + Offset(-r * .2, -r * .25), r * .6, Paint()..color = fg(base, z));
    }
  }

  void _bush(Offset b, double s, double hs, double z, Color dark, Color light) {
    final r = .9 * hs * s;
    cv.drawCircle(b + Offset(r * .2, -r * .5), r, Paint()..color = fg(dark, z));
    cv.drawCircle(b + Offset(-r * .7, -r * .35), r * .75, Paint()..color = fg(darken(dark, .1), z));
    cv.drawCircle(b + Offset(-r * .1, -r * .8), r * .62, Paint()..color = fg(light, z));
  }

  void _cactus(Offset b, double s, double hs, double z, bool far) {
    cv.drawOval(Rect.fromCenter(center: b + Offset(s * .6, 0), width: 2.6 * hs * s, height: math.max(1.5, .6 * hs * s)), Paint()..color = Colors.black.withValues(alpha: .2 * (1 - _fogK(z))));
    final body = fg(const Color(0xFF4E8B45), z), lit = fg(const Color(0xFF79B25E), z), dark = fg(const Color(0xFF356A38), z);
    void arm(double side, double y0, double reach, double up) {
      final w0 = .34 * hs * s;
      final p = Paint()
        ..color = body
        ..style = PaintingStyle.stroke
        ..strokeWidth = w0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      cv.drawPath(
        Path()
          ..moveTo(b.dx, b.dy - y0 * hs * s)
          ..lineTo(b.dx + side * reach * hs * s, b.dy - y0 * hs * s)
          ..lineTo(b.dx + side * reach * hs * s, b.dy - (y0 + up) * hs * s),
        p,
      );
    }

    arm(-1, 1.7, .85, 1.05);
    arm(1, 2.3, .8, .9);
    final rr = RRect.fromLTRBR(b.dx - .3 * hs * s, b.dy - 3.6 * hs * s, b.dx + .3 * hs * s, b.dy, Radius.circular(.3 * hs * s));
    cv.drawRRect(rr, Paint()..color = body);
    cv.drawRRect(RRect.fromLTRBR(b.dx - .3 * hs * s, b.dy - 3.5 * hs * s, b.dx - .08 * hs * s, b.dy, Radius.circular(.18 * hs * s)), Paint()..color = lit);
    cv.drawRRect(RRect.fromLTRBR(b.dx + .14 * hs * s, b.dy - 3.5 * hs * s, b.dx + .3 * hs * s, b.dy, Radius.circular(.1 * hs * s)), Paint()..color = dark);
  }

  void _rock(Offset b, double s, double hs, double z, double seed, Color lit, Color dark, {bool snow = false}) {
    final r = 1.4 * hs * s;
    cv.drawOval(Rect.fromCenter(center: b + Offset(r * .55, 0), width: r * 3.0, height: math.max(1.5, r * .5)), Paint()..color = Colors.black.withValues(alpha: .22 * (1 - _fogK(z))));
    final pts = [Offset(-1.2, 0), Offset(-1.0, -.7), Offset(-.35, -1.15), Offset(.45, -1.0), Offset(1.1, -.45), Offset(1.25, 0)];
    Path poly(List<Offset> q) {
      final p = Path()..moveTo(b.dx + q[0].dx * r, b.dy + q[0].dy * r);
      for (final o in q.skip(1)) {
        p.lineTo(b.dx + o.dx * r, b.dy + o.dy * r);
      }
      return p..close();
    }

    cv.drawPath(poly(pts), Paint()..color = fg(dark, z));
    cv.drawPath(poly([pts[0], pts[1], pts[2], const Offset(-.1, -.5), const Offset(-.3, 0)]), Paint()..color = fg(lit, z));
    cv.drawPath(poly([pts[2], pts[3], const Offset(.4, -.6), const Offset(-.1, -.5)]), Paint()..color = fg(lighten(lit, .2), z));
    if (snow) cv.drawPath(poly([pts[1], pts[2], pts[3], const Offset(.2, -.8), const Offset(-.6, -.75)]), Paint()..color = fg(const Color(0xFFF6F9FC), z));
  }

  void _flowers(double x, double y, double z, int id) {
    final s = cam.scale(z);
    final b = cam.p(x, y, z);
    for (var i = 0; i < 6; i++) {
      final c = [const Color(0xFFFFE066), const Color(0xFFFFFFFF), const Color(0xFFFF7AA8), const Color(0xFFB892FF)][i % 4];
      final o = Offset((_hash(id, 40 + i) - .5) * 2.6 * s, -_hash(id, 50 + i) * .5 * s);
      cv.drawCircle(b + o, math.max(.9, .09 * s), Paint()..color = fg(c, z));
    }
  }

  void _delineator(double x, double y, double z) {
    final a = cam.p(x, y, z), b = cam.p(x, y + 1.0, z);
    final sc = cam.scale(z);
    cv.drawLine(a, b, Paint()
      ..color = fg(const Color(0xFFF2F2EE), z)
      ..strokeWidth = math.max(1.0, .11 * sc)
      ..strokeCap = StrokeCap.butt);
    cv.drawLine(Offset(b.dx, b.dy + .08 * sc), Offset(b.dx, b.dy + .22 * sc), Paint()
      ..color = fg(const Color(0xFFFF8A1F), z)
      ..strokeWidth = math.max(1.0, .11 * sc));
  }

  void _post(double x, double y, double z) {
    final s = cam.scale(z);
    final b = cam.p(x, y, z);
    cv.drawRect(Rect.fromLTRB(b.dx - .05 * s, b.dy - .95 * s, b.dx + .05 * s, b.dy), Paint()..color = fg(const Color(0xFF6A7078), z));
  }

  void _pole(double x, double y, double z, double xn, double yn, double zn) {
    final s = cam.scale(z);
    final b = cam.p(x, y, z);
    final top = cam.p(x, y + 7.2, z);
    cv.drawRect(Rect.fromLTRB(b.dx - .12 * s, top.dy, b.dx + .12 * s, b.dy), Paint()..color = fg(const Color(0xFF6B4C34), z));
    cv.drawRect(Rect.fromLTRB(b.dx - 1.1 * s, top.dy + .25 * s, b.dx + 1.1 * s, top.dy + .45 * s), Paint()..color = fg(const Color(0xFF5A402C), z));
    final wp = Paint()
      ..color = fg(const Color(0xFF2A2D33), zn).withValues(alpha: .8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(.7, .035 * s);
    for (final dx in const [-.95, 0.0, .95]) {
      final a = cam.p(x + dx, y + 7.0, z), c2 = cam.p(xn + dx, yn + 7.0, zn);
      final mid = Offset((a.dx + c2.dx) / 2, (a.dy + c2.dy) / 2 + 2.2 * (s + cam.scale(zn)) / 2);
      cv.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, c2.dx, c2.dy),
        wp,
      );
    }
  }

  void _billboard(double x, double y, double z, double side) {
    // two posts and a board turned towards the road
    const len = 4.4, h0 = 3.2, h1 = 7.0;
    final ax = -side * .7, az = -.7; // direction the board runs in
    var p0 = V3(x + ax * len * -1, y, z + az * len * -1), p1 = V3(x + ax * len, y, z + az * len);
    if (p0.x > p1.x) {
      final t = p0;
      p0 = p1;
      p1 = t;
    }
    final bl = cam.p(p0.x, y + h0, p0.z), br = cam.p(p1.x, y + h0, p1.z), tl = cam.p(p0.x, y + h1, p0.z);
    final tr = cam.p(p1.x, y + h1, p1.z);
    final g0 = cam.p(p0.x, y, p0.z), g1 = cam.p(p1.x, y, p1.z);
    final sa = cam.scale(p0.z), sb = cam.scale(p1.z);
    for (final e in [(g0, bl, sa), (g1, br, sb)]) {
      cv.drawRect(Rect.fromLTRB(e.$1.dx - .13 * e.$3, e.$2.dy, e.$1.dx + .13 * e.$3, e.$1.dy), Paint()..color = fg(const Color(0xFF59606A), z));
    }
    final path = Path()
      ..moveTo(bl.dx, bl.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(tl.dx, tl.dy)
      ..close();
    cv.drawPath(path, Paint()..color = fg(const Color(0xFF0F1D3D), z));
    cv.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, .14 * (sa + sb) / 2)
        ..color = fg(const Color(0xFFE5B73B), z),
    );
    // text, sheared onto the board
    final tp = _king();
    final u = Offset(br.dx - bl.dx, br.dy - bl.dy), v = Offset(tl.dx - bl.dx, tl.dy - bl.dy);
    final sx = .82 / tp.width, sy = .5 / tp.height;
    cv.save();
    cv.transform(Float64List.fromList([
      u.dx * sx, u.dy * sx, 0, 0, //
      -v.dx * sy, -v.dy * sy, 0, 0,
      0, 0, 1, 0,
      bl.dx + u.dx * .09 + v.dx * .75, bl.dy + u.dy * .09 + v.dy * .75, 0, 1,
    ]));
    tp.paint(cv, Offset.zero);
    cv.restore();
  }

  // ------------------------------------------------------------------------------------------------ traffic and bike
  void _traffic(List<_Item> items) {
    final lat0 = _lat(D), latd0 = _latD(D), hill0 = _hill(D);
    for (final o in g.objs) {
      final z = o.z;
      if (z < -cam.back + 1.3 || z > 200) continue;
      final ox = _lat(D + z) - lat0 - latd0 * z;
      final oy = _hill(D + z) - hill0;
      final yaw = math.atan(_latD(D + z) - latd0);
      if (o.kind == 2) {
        items.add(_Item(z, (c) => _bolt(o.lx + ox, oy, z)));
      } else {
        items.add(_Item(z, (c) => _vehicle(o, o.lx + ox, oy, z, yaw)));
      }
    }
  }

  void _bolt(double x, double y, double z) {
    final s = cam.scale(z);
    final bob = math.sin(g.time * 4 + z) * .12;
    final c = cam.p(x, y + 1.25 + bob, z);
    final r = .62 * s;
    final spin = .3 + .7 * math.cos(g.time * 3.2 + z * .2).abs();
    cv.drawCircle(c, r * 2.6, Paint()..shader = ui.Gradient.radial(c, r * 2.6, [const Color(0x99FFD34D), const Color(0x00FFD34D)]));
    cv.save();
    cv.translate(c.dx, c.dy);
    cv.scale(spin, 1);
    cv.drawCircle(Offset.zero, r, Paint()..shader = ui.Gradient.linear(Offset(-r, -r), Offset(r, r), [const Color(0xFFFFE680), const Color(0xFFE8A200)]));
    cv.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, r * .12)
        ..color = const Color(0xFFFFF4C2),
    );
    final b = Path()
      ..moveTo(r * .1, -r * .72)
      ..lineTo(-r * .42, r * .1)
      ..lineTo(-r * .05, r * .1)
      ..lineTo(-r * .15, r * .72)
      ..lineTo(r * .42, -r * .12)
      ..lineTo(r * .05, -r * .12)
      ..close();
    cv.drawPath(b, Paint()..color = const Color(0xFF1B2744));
    cv.restore();
  }

  void _vehicleShadow(double x, double y, double z, double hw, double hl, double yaw) {
    final k = 1 - _fogK(z) * .8;
    final pts = <Offset>[];
    const n = 20;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      final ca = math.cos(a), sa = math.sin(a);
      // a rounded box (superellipse) so the shadow has soft corners
      final lx = ca.sign * math.pow(ca.abs(), .45) * hw, lz = sa.sign * math.pow(sa.abs(), .45) * hl;
      final wx = x + lx * math.cos(yaw) + lz * math.sin(yaw) + .75, wz = z - lx * math.sin(yaw) + lz * math.cos(yaw) + 1.0;
      pts.add(cam.p(wx, y, wz));
    }
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    cv.drawPath(path, Paint()..color = Colors.black.withValues(alpha: .26 * k));
  }

  void _vehicle(MotoObj o, double x, double y, double z, double yaw) {
    final m = _meshFor(o);
    var vx = x, vy = y, vyaw = yaw, vroll = 0.0;
    if (o.hit) {
      // thrown aside by the blow: slides, spins and bounces
      final t = o.hitT;
      vx += o.hitDir * t * 5.5;
      vyaw += o.hitDir * t * 4.2;
      vy += (math.sin(t * 6).abs() * (o.kind == 3 ? 1.4 : .55)) * math.max(0.0, 1 - t * .5);
      vroll = o.hitDir * math.min(1.2, t * 2.6);
    } else if (o.kind == 3) {
      // a rider leans into every little weave
      vroll = -math.cos(g.time * 1.3 + o.phase) * .14;
    } else {
      vroll = math.sin(g.time * 2.1 + o.speed) * .008; // a car settles and rocks on its springs
    }
    if (o.kind == 1) {
      _vehicleShadow(vx, y, z, 1.35 * o.scale, 4.9 * o.scale, vyaw);
    } else if (o.kind == 3) {
      _vehicleShadow(vx, y, z, .5 * o.scale, 1.2 * o.scale, vyaw);
    } else {
      _vehicleShadow(vx, y, z, 1.0 * o.scale, 2.35 * o.scale, vyaw);
    }
    _drawMesh(m, Xform(t: V3(vx, vy, z), yaw: vyaw, roll: vroll, scale: o.scale), z);
  }

  // ------------------------------------------------------------------------------------------------ meshes
  void _drawMesh(Mesh m, Xform xf, double zRef) {
    final eye = V3(cam.camX, cam.camY, -cam.back);
    final l = _l;
    final list = <_PF>[];
    for (final f in m.faces) {
      final tv = [for (final p in f.v) xf.apply(p)];
      final nr = (tv[1] - tv[0]).cross(tv[2] - tv[0]);
      final nl = nr.length;
      if (nl < 1e-9) continue;
      final n = nr * (1 / nl);
      var cx = 0.0, cy = 0.0, cz = 0.0;
      for (final p in tv) {
        cx += p.x;
        cy += p.y;
        cz += p.z;
      }
      final c = V3(cx / tv.length, cy / tv.length, cz / tv.length);
      final ev = eye - c;
      if (n.dot(ev) <= 0) continue;
      list.add(_PF(f, tv, n, c, ev.dot(ev)));
    }
    list.sort((a, b) => b.d.compareTo(a.d));
    final fogK = _fogK(zRef);
    final warm = Color.lerp(const Color(0xFFFFFFFF), th.sun, .55)!;
    final fill = Paint();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..strokeJoin = StrokeJoin.round;
    for (final pf in list) {
      final f = pf.f;
      Color col;
      if (f.emissive) {
        col = lighten(f.color, .12);
      } else {
        final diff = math.max(0.0, pf.n.dot(l));
        final hemi = .5 + .5 * pf.n.y;
        final k = .36 + .16 * hemi + .62 * diff;
        final r = k * (.72 + .28 * warm.r);
        final gg = k * (.72 + .28 * warm.g), bb = k * (.72 + .28 * warm.b);
        final b = f.color;
        var rr = (b.r * r).clamp(0.0, 1.0), g2 = (b.g * gg).clamp(0.0, 1.0), b2 = (b.b * bb).clamp(0.0, 1.0);
        if (f.gloss > 0) {
          final view = (eye - pf.c).unit;
          final hv = (l + view).unit;
          final sp = math.pow(math.max(0.0, pf.n.dot(hv)), f.glass ? 22 : 40).toDouble() * f.gloss * .5;
          rr = math.min(1.0, rr + sp);
          g2 = math.min(1.0, g2 + sp);
          b2 = math.min(1.0, b2 + sp);
          if (f.glass) {
            rr = rr * .75 + th.mid.r * .25 * k;
            g2 = g2 * .75 + th.mid.g * .25 * k;
            b2 = b2 * .75 + th.mid.b * .25 * k;
          }
        }
        col = Color.from(alpha: 1, red: rr, green: g2, blue: b2);
      }
      if (fogK > .01) col = Color.lerp(col, th.fog, fogK * .9)!;
      final pts = [for (final p in pf.v) cam.p(p.x, p.y, p.z)];
      var minX = pts[0].dx, maxX = minX, minY = pts[0].dy, maxY = minY;
      for (final p in pts) {
        minX = math.min(minX, p.dx);
        maxX = math.max(maxX, p.dx);
        minY = math.min(minY, p.dy);
        maxY = math.max(maxY, p.dy);
      }
      if (maxX - minX < .6 && maxY - minY < .6) continue;
      final path = Path()..moveTo(pts[0].dx, pts[0].dy);
      for (var i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      path.close();
      fill.color = col;
      cv.drawPath(path, fill);
      stroke.color = col;
      cv.drawPath(path, stroke);
      if (f.emissive && zRef < 90) {
        final c = Offset((minX + maxX) / 2, (minY + maxY) / 2);
        final r = math.max(maxX - minX, maxY - minY);
        cv.drawCircle(c, r * 1.5, Paint()..shader = ui.Gradient.radial(c, r * 1.5, [const Color(0x66FF3322), const Color(0x00FF3322)]));
      }
    }
  }

  // ------------------------------------------------------------------------------------------------ overlays
  void _effects(double spK) {
    final hot = g.crashed;
    // speed lines rushing out of the vanishing point
    final a = clampd((g.kmh - 35) / 150, 0, 1) * .3;
    if (a > .01 && !hot && !g.lowQuality) {
      final vp = Offset(w / 2 - cam.camX * 4, cam.hy);
      final p = Paint()
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < 26; i++) {
        final ang = _hash(i, 70) * 6.283;
        final ph = (g.time * (1.2 + _hash(i, 71) * 1.2) + _hash(i, 72)) % 1;
        final r0 = w * (.3 + ph * .9), r1 = r0 + w * (.12 + .3 * ph) * (.5 + spK);
        final dir = Offset(math.cos(ang), math.sin(ang) * .9);
        if (dir.dy < -.15) continue;
        p
          ..strokeWidth = .8 + ph * 1.4
          ..color = Colors.white.withValues(alpha: a * ph);
        cv.drawLine(vp + dir * r0, vp + dir * r1, p);
      }
    }
    // cinematic grade: warm light from the sun side, a dark vignette that closes in with speed and braking
    cv.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..shader = ui.Gradient.linear(Offset(w * .8, 0), Offset(w * .2, h * .6), [th.sun.withValues(alpha: .13), th.sun.withValues(alpha: 0)]));
    final vig = .32 + spK * .16 + g.brakeK * .1;
    cv.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..shader = ui.Gradient.radial(Offset(w / 2, h * .5), math.max(w, h) * .72, [const Color(0x00000000), const Color(0x00000000), Color.fromARGB((vig * 255).round().clamp(0, 255), 0, 0, 0)], [0, .55, 1]),
    );
    if (hot) {
      final k = clampd(1 - g.crashT / 1.4, 0, 1);
      cv.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Color.fromARGB((k * 120).round(), 255, 255, 255));
      cv.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..shader = ui.Gradient.radial(Offset(w / 2, h * .5), w * .9, [const Color(0x00B01010), Color.fromARGB((clampd(g.crashT * .5, 0, .34) * 255).round(), 150, 10, 10)]));
    }
  }
}
