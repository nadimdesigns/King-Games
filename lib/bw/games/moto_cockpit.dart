import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';

import 'moto_game.dart';
import 'moto_scene.dart' show motoThemeAt;

ui.Shader _g(Offset a, Offset b, List<Color> colors, [List<double>? stops]) => ui.Gradient.linear(a, b, colors, stops ?? [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]);

/// What the rider sees of his own bike: the blue fairing, the windscreen, the dial with speed / gear / revs, the handlebar with
/// two gloved hands and the two mirrors (which show the road behind). Everything is drawn in code and turns with the steering.
class CockpitPainter extends CustomPainter {
  CockpitPainter(this.g);
  final MotoGameState g;

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;

  static final Map<String, TextPainter> _tp = {};
  static TextPainter _text(String s, double size, Color c, {FontWeight weight = FontWeight.w800, double spacing = 0}) {
    final key = '$s|$size|${c.toARGB32()}|${weight.value}';
    return _tp[key] ??= TextPainter(text: TextSpan(text: s, style: TextStyle(color: c, fontSize: size, fontWeight: weight, letterSpacing: spacing, height: 1)), textDirection: TextDirection.ltr)..layout();
  }

  late Canvas cv;
  late double w, h, u;

  @override
  void paint(Canvas canvas, Size size) {
    cv = canvas;
    w = size.width;
    h = size.height;
    u = w / 390;
    final sk = g.shake, vib = g.kmh / 245;
    canvas.save();
    canvas.translate(math.sin(g.time * 43) * (sk * 4 + vib * .6) * u, math.sin(g.time * 57) * (sk * 4 + vib * .8) * u + g.brakeK * 5 * u);
    _fairing();
    _screen();
    _dash();
    // the handlebar turns with the steering
    final steer = g.lean * .16;
    canvas.save();
    canvas.translate(w * .5, h * .905);
    canvas.rotate(steer);
    canvas.translate(-w * .5, -h * .905);
    _bar();
    _mirror(left: true);
    _mirror(left: false);
    _hand(left: true);
    _hand(left: false);
    canvas.restore();
    canvas.restore();
  }

  // ------------------------------------------------------------------------------------------------ fairing + windscreen
  void _fairing() {
    final body = Path()
      ..moveTo(w * .12, h)
      ..cubicTo(w * .16, h * .93, w * .27, h * .875, w * .38, h * .845)
      ..cubicTo(w * .44, h * .83, w * .47, h * .823, w * .5, h * .823)
      ..cubicTo(w * .53, h * .823, w * .56, h * .83, w * .62, h * .845)
      ..cubicTo(w * .73, h * .875, w * .84, h * .93, w * .88, h)
      ..close();
    cv.drawPath(body, Paint()..shader = _g(Offset(0, h * .82), Offset(0, h), const [Color(0xFF2F6BD6), Color(0xFF16408F), Color(0xFF071A45)], [0, .45, 1]));
    // a bright shoulder line and a dark centre panel
    cv.drawPath(
      Path()
        ..moveTo(w * .2, h * .925)
        ..cubicTo(w * .3, h * .88, w * .4, h * .852, w * .5, h * .85)
        ..cubicTo(w * .6, h * .852, w * .7, h * .88, w * .8, h * .925),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * u
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x66BFDBFF),
    );
    final panel = Path()
      ..moveTo(w * .33, h)
      ..cubicTo(w * .34, h * .93, w * .42, h * .875, w * .5, h * .872)
      ..cubicTo(w * .58, h * .875, w * .66, h * .93, w * .67, h)
      ..close();
    cv.drawPath(panel, Paint()..shader = _g(Offset(0, h * .87), Offset(0, h), const [Color(0xFF0E1830), Color(0xFF04091A)]));
  }

  void _screen() {
    final path = Path()
      ..moveTo(w * .30, h * .838)
      ..cubicTo(w * .32, h * .79, w * .36, h * .748, w * .38, h * .735)
      ..quadraticBezierTo(w * .5, h * .722, w * .62, h * .735)
      ..cubicTo(w * .64, h * .748, w * .68, h * .79, w * .70, h * .838)
      ..quadraticBezierTo(w * .5, h * .822, w * .30, h * .838)
      ..close();
    cv.drawPath(path, Paint()..shader = _g(Offset(0, h * .73), Offset(0, h * .84), const [Color(0x2E102A55), Color(0x66081A3C)]));
    // glare
    cv.save();
    cv.clipPath(path);
    cv.drawPath(
      Path()
        ..moveTo(w * .36, h * .735)
        ..lineTo(w * .43, h * .735)
        ..lineTo(w * .37, h * .84)
        ..lineTo(w * .32, h * .84)
        ..close(),
      Paint()..color = const Color(0x1AFFFFFF),
    );
    cv.restore();
    cv.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * u
        ..shader = _g(Offset(0, h * .73), Offset(0, h * .84), const [Color(0xAAD6E6FF), Color(0x33FFFFFF)]),
    );
  }

  // ------------------------------------------------------------------------------------------------ dial
  void _dash() {
    final c = Offset(w * .5, h * .905), r = w * .105;
    // housing
    cv.drawCircle(c + Offset(0, 3 * u), r * 1.22, Paint()..color = const Color(0x66000000));
    cv.drawCircle(c, r * 1.2, Paint()..shader = _g(c - Offset(0, r), c + Offset(0, r), const [Color(0xFF3A404C), Color(0xFF0B0E16)]));
    cv.drawCircle(c, r * 1.07, Paint()..color = const Color(0xFF05070D));
    // revs: a coloured arc that fills up
    const a0 = math.pi * .78, sweep = math.pi * 1.44;
    final arc = Rect.fromCircle(center: c, radius: r * .93);
    cv.drawArc(
      arc,
      a0,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * u
        ..color = const Color(0xFF1A2236),
    );
    cv.drawArc(
      arc,
      a0,
      sweep * clampd(g.rpm, 0, 1),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * u
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.sweep(c, const [Color(0xFF2BE38B), Color(0xFFFFD23A), Color(0xFFFF3B30)], [0, .55, 1], TileMode.clamp, a0, a0 + sweep),
    );
    // ticks for the speed
    final tick = Paint()
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFB8C4DD);
    for (var i = 0; i <= 12; i++) {
      final a = a0 + sweep * i / 12;
      final big = i % 2 == 0;
      tick.strokeWidth = (big ? 1.8 : 1.0) * u;
      cv.drawLine(c + Offset(math.cos(a), math.sin(a)) * (r * (big ? .74 : .79)), c + Offset(math.cos(a), math.sin(a)) * r * .86, tick);
    }
    // needle
    final na = a0 + sweep * clampd(g.kmh / 250, 0, 1);
    final nd = Offset(math.cos(na), math.sin(na));
    cv.drawLine(c - nd * r * .1, c + nd * r * .84, Paint()
      ..color = const Color(0xFFFF4A3A)
      ..strokeWidth = 2.4 * u
      ..strokeCap = StrokeCap.round);
    cv.drawCircle(c, 4.5 * u, Paint()..color = const Color(0xFF222733));
    // digital speed and gear
    final sp = _text('${g.kmh.round()}', 25 * u, Colors.white);
    sp.paint(cv, c + Offset(-sp.width / 2, -sp.height * .15));
    final kmh = _text('km/h', 8.5 * u, const Color(0xFF9FB0D2), weight: FontWeight.w700, spacing: .6);
    kmh.paint(cv, c + Offset(-kmh.width / 2, r * .46));
    final gt = _text(g.countdown > 0 ? 'N' : '${g.gear}', 17 * u, const Color(0xFF7CFFB0));
    gt.paint(cv, c + Offset(-gt.width / 2, -r * .62));
    // lamps: brake (red) and shifting (amber)
    final lamp = Paint()..style = PaintingStyle.fill;
    cv.drawCircle(c + Offset(-r * .62, r * .42), 3.6 * u, lamp..color = g.brakeK > .2 ? const Color(0xFFFF3B30) : const Color(0xFF3B1210));
    cv.drawCircle(c + Offset(r * .62, r * .42), 3.6 * u, lamp..color = g.shiftT > 0 ? const Color(0xFFFFB02E) : const Color(0xFF3A2A0A));
    // glass over the dial
    cv.drawCircle(c, r * 1.07, Paint()..shader = _g(c - Offset(r, r), c + Offset(r, r), const [Color(0x2EFFFFFF), Color(0x00FFFFFF), Color(0x14FFFFFF)], [0, .5, 1]));
  }

  // ------------------------------------------------------------------------------------------------ handlebar
  void _bar() {
    for (final sd in const [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(w * .5, h * .893)
        ..cubicTo(w * (.5 + sd * .18), h * .876, w * (.5 + sd * .36), h * .9, w * (.5 + sd * .465), h * .935);
      cv.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14 * u
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF14171D),
      );
      cv.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9 * u
          ..strokeCap = StrokeCap.round
          ..shader = _g(Offset(0, h * .87), Offset(0, h * .94), const [Color(0xFFE9EDF4), Color(0xFF7D8594), Color(0xFF2A2F39)]),
      );
      // switch housing near the grip
      final hx = w * (.5 + sd * .33);
      cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(hx, h * .901), width: 42 * u, height: 26 * u), Radius.circular(9 * u)), Paint()..shader = _g(Offset(0, h * .89), Offset(0, h * .915), const [Color(0xFF3A3F49), Color(0xFF0F1218)]));
      cv.drawCircle(Offset(hx - sd * 8 * u, h * .9), 3 * u, Paint()..color = const Color(0xFF5CE08D));
      cv.drawCircle(Offset(hx + sd * 6 * u, h * .9), 3 * u, Paint()..color = const Color(0xFFFF8A3A));
    }
  }

  void _hand({required bool left}) {
    final sd = left ? -1.0 : 1.0;
    final cx = w * (.5 + sd * .395), cy = h * .958;
    final brake = g.brakeK;
    cv.save();
    cv.translate(cx, cy);
    cv.rotate(sd * -.12);
    // sleeve running off the bottom of the screen
    final sleeve = Path()
      ..moveTo(-34 * u, 70 * u)
      ..lineTo(-30 * u, 8 * u)
      ..quadraticBezierTo(0, -4 * u, 30 * u, 8 * u)
      ..lineTo(34 * u, 70 * u)
      ..close();
    cv.drawPath(sleeve, Paint()..shader = _g(const Offset(-30, 0), const Offset(30, 0), const [Color(0xFF151922), Color(0xFF2C3340), Color(0xFF12151C)]));
    // cuff
    cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, 6 * u), width: 64 * u, height: 14 * u), Radius.circular(6 * u)), Paint()..color = const Color(0xFF0B0D12));
    cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, 6 * u), width: 64 * u, height: 3 * u), Radius.circular(2 * u)), Paint()..color = const Color(0xFFE8731F));
    // the back of the glove
    final back = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, -20 * u), width: 70 * u, height: 54 * u), Radius.circular(24 * u));
    cv.drawRRect(back.shift(Offset(0, 3 * u)), Paint()..color = const Color(0x55000000));
    cv.drawRRect(back, Paint()..shader = _g(Offset(0, -48 * u), Offset(0, 8 * u), const [Color(0xFFEDEFF3), Color(0xFFB5BAC4), Color(0xFF7B818D)]));
    // knuckle guard + stitching
    cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, -34 * u), width: 54 * u, height: 14 * u), Radius.circular(7 * u)), Paint()..shader = _g(Offset(0, -42 * u), Offset(0, -26 * u), const [Color(0xFF3B404B), Color(0xFF15181F)]));
    final seam = Paint()
      ..color = const Color(0x55000000)
      ..strokeWidth = 1.2 * u;
    cv.drawLine(Offset(0, -26 * u), Offset(0, 4 * u), seam);
    // fingers curl over the grip; the index finger pulls the brake lever
    for (var i = 0; i < 4; i++) {
      final fx = (-24 + i * 16) * u;
      final pull = i == (left ? 3 : 0) ? brake * 5 * u : 0.0;
      final f = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(fx, -52 * u - pull), width: 15 * u, height: 28 * u), Radius.circular(8 * u));
      cv.drawRRect(f, Paint()..shader = _g(Offset(fx - 8 * u, 0), Offset(fx + 8 * u, 0), const [Color(0xFF9097A4), Color(0xFFF1F3F7), Color(0xFF9097A4)]));
      cv.drawRRect(f, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 * u
        ..color = const Color(0x44000000));
    }
    // thumb on the inner side
    cv.save();
    cv.translate(-sd * 36 * u, -26 * u);
    cv.rotate(-sd * .5);
    cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 16 * u, height: 32 * u), Radius.circular(8 * u)), Paint()..shader = _g(Offset(-8 * u, 0), Offset(8 * u, 0), const [Color(0xFF9097A4), Color(0xFFEEF0F5), Color(0xFF8A909C)]));
    cv.restore();
    // the brake lever (on the right hand the front brake; both pull in together here)
    cv.drawLine(
      Offset(sd * 14 * u, -66 * u - brake * 6 * u),
      Offset(sd * (-30 + 20 * brake) * u, -92 * u + brake * 8 * u),
      Paint()
        ..color = const Color(0xFFCDD3DD)
        ..strokeWidth = 4 * u
        ..strokeCap = StrokeCap.round,
    );
    cv.restore();
  }

  // ------------------------------------------------------------------------------------------------ mirrors
  void _mirror({required bool left}) {
    final sd = left ? -1.0 : 1.0;
    final c = Offset(w * (.5 + sd * .352), h * .722);
    final rx = w * .108, ry = h * .045;
    // stalk
    cv.drawLine(
      Offset(w * (.5 + sd * .32), h * .895),
      c + Offset(-sd * 8 * u, ry * .9),
      Paint()
        ..color = const Color(0xFF14171D)
        ..strokeWidth = 7 * u
        ..strokeCap = StrokeCap.round,
    );
    cv.drawLine(
      Offset(w * (.5 + sd * .32), h * .895),
      c + Offset(-sd * 8 * u, ry * .9),
      Paint()
        ..color = const Color(0xFF8E96A5)
        ..strokeWidth = 3 * u
        ..strokeCap = StrokeCap.round,
    );
    cv.save();
    cv.translate(c.dx, c.dy);
    cv.rotate(sd * .14);
    final rim = Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2);
    final glass = rim.deflate(4 * u);
    cv.drawOval(rim.shift(Offset(0, 3 * u)), Paint()..color = const Color(0x55000000));
    cv.drawOval(rim, Paint()..shader = _g(rim.topLeft, rim.bottomRight, const [Color(0xFF3D434F), Color(0xFF0B0D12)]));
    cv.save();
    cv.clipPath(Path()..addOval(glass));
    if (!g.lowQuality) _rearView(glass, sd);
    cv.restore();
    cv.drawOval(
      glass,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * u
        ..color = const Color(0xFFC9D0DC),
    );
    // curved highlight on the glass
    cv.drawArc(glass.deflate(5 * u), math.pi * 1.1, math.pi * .45, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * u
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x55FFFFFF));
    cv.restore();
  }

  /// The road behind, in a mirror: sky, fields, the two road edges meeting at a point and every vehicle that has been passed.
  void _rearView(Rect r, double sd) {
    final th = motoThemeAt(g.distM);
    final vp = Offset(r.center.dx - sd * r.width * .1 - g.px * r.width * .02, r.top + r.height * .46);
    cv.drawRect(r, Paint()..shader = _g(r.topCenter, vp, [th.top, th.low]));
    cv.drawRect(Rect.fromLTRB(r.left, vp.dy, r.right, r.bottom), Paint()..color = th.gA);
    // road
    final road = Path()
      ..moveTo(vp.dx - 2 * u, vp.dy)
      ..lineTo(vp.dx + 2 * u, vp.dy)
      ..lineTo(vp.dx + r.width * .9 + sd * r.width * .12, r.bottom)
      ..lineTo(vp.dx - r.width * .9 + sd * r.width * .12, r.bottom)
      ..close();
    cv.drawPath(road, Paint()..color = const Color(0xFF454952));
    // dashed centre lines sliding towards the viewer
    final dash = Paint()
      ..color = const Color(0xDDEFEFEF)
      ..strokeWidth = 1.2 * u;
    for (var k = 0; k < 5; k++) {
      final t = ((k + (g.distM / 6 % 1)) / 5);
      final y = vp.dy + (r.bottom - vp.dy) * t * t;
      final x = vp.dx + sd * r.width * .12 * t;
      cv.drawLine(Offset(x, y), Offset(x, y + 3 * u + 5 * u * t), dash);
    }
    // vehicles we have passed, getting smaller as they fall behind
    for (final o in g.objs) {
      if (o.kind == 2 || o.z > -2 || o.z < -80) continue;
      final t = 1 - clampd((-o.z - 2) / 78, 0, 1);
      final s = t * t;
      final x = vp.dx + (o.lx - g.px) * r.width * .09 * (.25 + s) + sd * r.width * .12 * s;
      final y = vp.dy + (r.bottom - vp.dy) * s * .95;
      final bw = (o.kind == 1 ? 16 : o.kind == 3 ? 6 : 12) * u * (.25 + s * 1.5), bh = bw * (o.kind == 1 ? 1.0 : .7);
      cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y - bh / 2), width: bw, height: bh), Radius.circular(2 * u)), Paint()..color = Color.lerp(o.color, th.fog, 1 - s * .9)!);
    }
    // a tint of glass
    cv.drawRect(r, Paint()..color = const Color(0x1A1A3A66));
  }
}
