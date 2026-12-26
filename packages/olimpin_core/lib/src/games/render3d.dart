import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// A tiny perspective camera for board games, drawn with the plain 2D canvas (no 3D engine, no native code).
///
/// The game keeps its own flat coordinates `(gx, gy)` with `gy` growing towards the player. A point can also have a height `z`
/// above the table. The camera sits in front of the table (large `gy`), looks down at it at [pitch] radians, and the picture is
/// scaled to fit the canvas. [unproject] turns a touch back into table coordinates so the game logic never sees the 3D.
class Cam3 {
  Cam3._(this.w, this.h, this._cy, this._cz, this._fy, this._fz, this._uy, this._uz, this._scale, this._ox, this._oy);

  /// Builds a camera for a table of [w] x [h] game units. [fit] lists the extreme points (gx, gy, z) that must stay on screen.
  factory Cam3.fit({
    required double w,
    required double h,
    required Size size,
    required List<(double, double, double)> fit,
    double pitch = 1.0,
    double distance = 2.2,
    EdgeInsets pad = const EdgeInsets.all(4),
    bool alignTop = false,
  }) {
    final r = distance * math.max(w, h);
    final cy = -r * math.cos(pitch), cz = r * math.sin(pitch);
    final fy = math.cos(pitch), fz = -math.sin(pitch);
    final uy = math.sin(pitch), uz = math.cos(pitch);
    (double, double) raw(double gx, double gy, double z) {
      final x = gx - w / 2, ya = h / 2 - gy;
      final vy = ya - cy, vz = z - cz;
      final depth = vy * fy + vz * fz;
      return (x / depth, -(vy * uy + vz * uz) / depth);
    }

    var minX = double.infinity, maxX = -double.infinity, minY = double.infinity, maxY = -double.infinity;
    for (final p in fit) {
      final q = raw(p.$1, p.$2, p.$3);
      minX = math.min(minX, q.$1);
      maxX = math.max(maxX, q.$1);
      minY = math.min(minY, q.$2);
      maxY = math.max(maxY, q.$2);
    }
    final availW = size.width - pad.horizontal, availH = size.height - pad.vertical;
    final scale = math.min(availW / (maxX - minX), availH / (maxY - minY));
    final ox = pad.left + (availW - (maxX - minX) * scale) / 2 - minX * scale;
    final oy = alignTop ? pad.top - minY * scale : pad.top + (availH - (maxY - minY) * scale) / 2 - minY * scale;
    return Cam3._(w, h, cy, cz, fy, fz, uy, uz, scale, ox, oy);
  }

  final double w, h;
  final double _cy, _cz, _fy, _fz, _uy, _uz, _scale, _ox, _oy;

  /// Game point (gx, gy) at height [z] to a pixel.
  Offset project(double gx, double gy, [double z = 0]) {
    final x = gx - w / 2, ya = h / 2 - gy;
    final vy = ya - _cy, vz = z - _cz;
    final depth = vy * _fy + vz * _fz;
    return Offset(_ox + x / depth * _scale, _oy - (vy * _uy + vz * _uz) / depth * _scale);
  }

  /// The table point under a pixel (at height [z]). Out of range touches are clamped to a sensible far distance.
  Offset unproject(Offset px, [double z = 0]) {
    final sx = (px.dx - _ox) / _scale, sy = (px.dy - _oy) / _scale;
    // ray direction in (x, ya, z) world space: f + right * sx - up * sy
    final dy = _fy - _uy * sy, dz = _fz - _uz * sy, dx = sx;
    if (dz > -1e-6) return Offset(w / 2 + dx * 1e3, h / 2 - dy * 1e3);
    final t = (z - _cz) / dz;
    final x = dx * t, ya = _cy + dy * t;
    return Offset(x + w / 2, h / 2 - ya);
  }

  /// An ellipse on the table (a circle of radius [r] seen in perspective), centred at the projected centre.
  Rect ellipse(double gx, double gy, double r, [double z = 0]) {
    final c = project(gx, gy, z);
    final rx = (project(gx + r, gy, z).dx - project(gx - r, gy, z).dx).abs() / 2;
    final ry = (project(gx, gy + r, z).dy - project(gx, gy - r, z).dy).abs() / 2;
    return Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
  }

  /// Pixels per game unit across the table at this spot.
  double unit(double gx, double gy, [double z = 0]) => (project(gx + .5, gy, z).dx - project(gx - .5, gy, z).dx).abs();

  Path quad(double x0, double y0, double x1, double y1, [double z = 0]) => Path()
    ..moveTo(project(x0, y0, z).dx, project(x0, y0, z).dy)
    ..lineTo(project(x1, y0, z).dx, project(x1, y0, z).dy)
    ..lineTo(project(x1, y1, z).dx, project(x1, y1, z).dy)
    ..lineTo(project(x0, y1, z).dx, project(x0, y1, z).dy)
    ..close();

  Path _poly(List<Offset> pts) {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final q in pts.skip(1)) {
      p.lineTo(q.dx, q.dy);
    }
    return p..close();
  }

  /// A solid block from (x0,y0) to (x1,y1), standing between heights z0 and z1: top and the faces the camera can see.
  void box(Canvas canvas, double x0, double y0, double x1, double y1, double z0, double z1, {required Color top, required Color side, Color? sideDark, Color? edge}) {
    final dark = sideDark ?? Color.lerp(side, const Color(0xFF000000), .25)!;
    // near face (towards the player)
    canvas.drawPath(_poly([project(x0, y1, z1), project(x1, y1, z1), project(x1, y1, z0), project(x0, y1, z0)]), Paint()..color = side);
    // left / right faces, when the camera can see them
    if (x1 <= w / 2) {
      canvas.drawPath(_poly([project(x1, y0, z1), project(x1, y1, z1), project(x1, y1, z0), project(x1, y0, z0)]), Paint()..color = dark);
    } else if (x0 >= w / 2) {
      canvas.drawPath(_poly([project(x0, y0, z1), project(x0, y1, z1), project(x0, y1, z0), project(x0, y0, z0)]), Paint()..color = dark);
    }
    final t = _poly([project(x0, y0, z1), project(x1, y0, z1), project(x1, y1, z1), project(x0, y1, z1)]);
    final rect = t.getBounds();
    canvas.drawPath(
      t,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(top, const Color(0xFFFFFFFF), .12)!, top, Color.lerp(top, const Color(0xFF000000), .18)!]).createShader(rect),
    );
    if (edge != null) {
      canvas.drawPath(t, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = edge);
    }
  }
}

Color lighten(Color c, double t) => Color.lerp(c, const Color(0xFFFFFFFF), t)!;
Color darken(Color c, double t) => Color.lerp(c, const Color(0xFF000000), t)!;

/// A soft contact shadow under something standing at (gx, gy).
void softShadow(Canvas canvas, Cam3 cam, double gx, double gy, double r, {double alpha = .38, Offset shift = const Offset(.28, .22)}) {
  final rect = cam.ellipse(gx + shift.dx * r, gy + shift.dy * r, r * 1.25);
  canvas.drawOval(
    rect,
    Paint()..shader = RadialGradient(colors: [Color.fromRGBO(0, 0, 0, alpha), Color.fromRGBO(0, 0, 0, alpha * .55), const Color(0x00000000)], stops: const [0, .55, 1]).createShader(rect),
  );
}

/// A glossy ball with the light at the top left.
void paintSphere(Canvas canvas, Offset c, double r, Color base, {bool specular = true}) {
  final rect = Rect.fromCircle(center: c, radius: r);
  canvas.drawCircle(
    c,
    r,
    Paint()..shader = RadialGradient(center: const Alignment(-.4, -.45), radius: 1.1, colors: [lighten(base, .5), base, darken(base, .55)], stops: const [0, .5, 1]).createShader(rect),
  );
  if (specular) paintSpecular(canvas, c, r);
}

void paintSpecular(Canvas canvas, Offset c, double r) {
  final at = c + Offset(-r * .36, -r * .42);
  final rect = Rect.fromCircle(center: at, radius: r * .34);
  canvas.drawCircle(at, r * .34, Paint()..shader = const RadialGradient(colors: [Color(0xE6FFFFFF), Color(0x00FFFFFF)]).createShader(rect));
}

/// A flat disc standing on the table (a carrom coin): a visible side and a lit top.
void paintDisc(Canvas canvas, Cam3 cam, double gx, double gy, double r, double height, {required Color top, required Color side, Color? ring}) {
  final tc = cam.project(gx, gy, height);
  final bottom = cam.ellipse(gx, gy, r);
  final topRect = cam.ellipse(gx, gy, r, height);
  final rx = topRect.width / 2;
  // side wall: the area between the bottom ellipse and the top ellipse
  final body = Path()
    ..addOval(bottom)
    ..addRect(Rect.fromLTRB(tc.dx - rx, tc.dy, tc.dx + rx, bottom.center.dy))
    ..fillType = PathFillType.nonZero;
  final bodyRect = Rect.fromLTRB(tc.dx - rx, tc.dy - topRect.height / 2, tc.dx + rx, bottom.bottom);
  canvas.drawPath(
    body,
    Paint()..shader = LinearGradient(colors: [lighten(side, .12), side, darken(side, .5)], stops: const [0, .45, 1]).createShader(bodyRect),
  );
  canvas.drawOval(topRect, Paint()..shader = RadialGradient(center: const Alignment(-.35, -.4), radius: 1.0, colors: [lighten(top, .22), top, darken(top, .22)], stops: const [0, .55, 1]).createShader(topRect));
  if (ring != null) {
    canvas.drawOval(Rect.fromCenter(center: topRect.center, width: topRect.width * .76, height: topRect.height * .76), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(.6, topRect.width * .045)
      ..color = ring);
  }
  canvas.drawOval(topRect, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .6
    ..color = const Color(0x33FFFFFF));
}

/// A cheap soft shadow under a whole board: a few stacked translucent quads (no blur filter, so it stays fast every frame).
void boardShadow(Canvas canvas, Cam3 cam, double x0, double y0, double x1, double y1, {double spread = 4}) {
  for (var i = 9; i >= 1; i--) {
    final e = spread * i / 9;
    canvas.drawPath(cam.quad(x0 - e, y0 - e + spread * .5, x1 + e, y1 + e + spread * .8), Paint()..color = const Color(0x0E000000));
  }
}

/// A tapered limb (a capsule wider at [a] than at [b], or the other way round) with soft cylindrical shading, for people and machines
/// drawn in code.
void limb(Canvas canvas, Offset a, Offset b, double wa, double wb, Color color, {double outline = 0, double shade = .3}) {
  final d = b - a;
  final len = d.distance;
  if (len < .01) return;
  final dir = d / len;
  final n = Offset(-dir.dy, dir.dx);
  final poly = Path()
    ..moveTo(a.dx + n.dx * wa / 2, a.dy + n.dy * wa / 2)
    ..lineTo(b.dx + n.dx * wb / 2, b.dy + n.dy * wb / 2)
    ..lineTo(b.dx - n.dx * wb / 2, b.dy - n.dy * wb / 2)
    ..lineTo(a.dx - n.dx * wa / 2, a.dy - n.dy * wa / 2)
    ..close();
  final capA = Path()..addOval(Rect.fromCircle(center: a, radius: wa / 2));
  final capB = Path()..addOval(Rect.fromCircle(center: b, radius: wb / 2));
  final path = Path.combine(PathOperation.union, Path.combine(PathOperation.union, poly, capA), capB);
  final mid = (a + b) / 2;
  final wm = (wa + wb) / 2;
  canvas.drawPath(
    path,
    Paint()..shader = ui.Gradient.linear(mid - n * wm / 2, mid + n * wm / 2, [lighten(color, shade * .7), color, darken(color, shade * 1.4)], const [0, .45, 1]),
  );
  if (outline > 0) {
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = outline
      ..color = darken(color, .6).withValues(alpha: .55));
  }
}
