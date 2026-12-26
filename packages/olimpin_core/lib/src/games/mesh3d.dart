import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'render3d.dart' show darken, lighten;

/// A tiny 3D mesh kit drawn with the plain 2D canvas (no 3D engine, no native code, so it ships in a Shorebird patch).
/// World units are metres: x to the right, y up, z forward (the way the road runs).

class V3 {
  const V3(this.x, this.y, this.z);
  final double x, y, z;
  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);
  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => math.sqrt(dot(this));
  V3 get unit {
    final l = length;
    return l < 1e-9 ? this : V3(x / l, y / l, z / l);
  }
}

/// One flat polygon of a mesh. The vertices run so that the normal (right-hand rule) points out of the solid.
class Face {
  Face(this.v, this.color, {this.gloss = 0, this.emissive = false, this.glass = false});
  final List<V3> v;
  Color color;
  double gloss;
  bool emissive, glass;

  /// A decal can carry a letter or number, drawn flat on the quad (bottom-left, bottom-right, top-right, top-left).
  String? text;
  Color textColor = const Color(0xFF000000);

  /// True when the vertices of a decal were reversed to face outwards (the quad order is then top-left first).
  bool flipped = false;
}

/// Rigid placement of a mesh: a roll about the z axis (through the origin), then a yaw about the y axis, then a move.
class Xform {
  const Xform({this.t = const V3(0, 0, 0), this.roll = 0, this.yaw = 0, this.scale = 1});
  final V3 t;
  final double roll, yaw, scale;
  V3 apply(V3 q) {
    final p = scale == 1 ? q : q * scale;
    final cr = math.cos(roll), sr = math.sin(roll);
    final x = p.x * cr - p.y * sr, y = p.x * sr + p.y * cr;
    final cy = math.cos(yaw), sy = math.sin(yaw);
    return V3(x * cy + p.z * sy + t.x, y + t.y, -x * sy + p.z * cy + t.z);
  }
}

class Mesh {
  final List<Face> faces = [];

  /// Flat marks lying on faces (suits, numbers, stripes). A renderer draws them after the solid faces.
  final List<Face> decals = [];

  Face decal(List<V3> v, Color c, V3 inside, {String? text, Color textColor = const Color(0xFF000000)}) {
    var cen = const V3(0, 0, 0);
    for (final p in v) {
      cen = cen + p;
    }
    cen = cen * (1 / v.length);
    final n = _newell(v);
    final flip = n.dot(cen - inside) < 0;
    final f = Face(flip ? v.reversed.toList() : v, c)
      ..text = text
      ..textColor = textColor
      ..flipped = flip;
    decals.add(f);
    return f;
  }

  /// A polygon whose normal must point along [want].
  List<Face> polyN(List<V3> v, Color c, V3 want, {double gloss = 0, bool emissive = false, bool glass = false}) {
    final n = _newell(v);
    if (n.length < 1e-9) return const [];
    final f = Face(n.dot(want) >= 0 ? v : v.reversed.toList(), c, gloss: gloss, emissive: emissive, glass: glass);
    faces.add(f);
    return [f];
  }

  /// A turned shape (chess piece, bowl): [prof] runs from the bottom up along the outside as (radius, height) pairs.
  List<Face> lathe(List<(double, double)> prof, Color c, {int sides = 18, double gloss = .6, V3 at = const V3(0, 0, 0)}) {
    final out = <Face>[];
    V3 ring(int k, int i) {
      final a = i * 2 * math.pi / sides;
      return at + V3(prof[k].$1 * math.cos(a), prof[k].$2, prof[k].$1 * math.sin(a));
    }

    for (var k = 0; k < prof.length - 1; k++) {
      final dr = prof[k + 1].$1 - prof[k].$1, dy = prof[k + 1].$2 - prof[k].$2;
      for (var i = 0; i < sides; i++) {
        final am = (i + .5) * 2 * math.pi / sides;
        final want = V3(dy * math.cos(am), -dr, dy * math.sin(am));
        out.addAll(polyN([ring(k, i), ring(k, i + 1), ring(k + 1, i + 1), ring(k + 1, i)], c, want, gloss: gloss));
      }
    }
    return out;
  }

  List<Face> poly(List<V3> v, Color c, V3 inside, {double gloss = 0, bool emissive = false, bool glass = false}) {
    final n = (v[1] - v[0]).cross(v[2] - v[0]);
    var cen = const V3(0, 0, 0);
    for (final p in v) {
      cen = cen + p;
    }
    cen = cen * (1 / v.length);
    final f = Face(n.dot(cen - inside) >= 0 ? v : v.reversed.toList(), c, gloss: gloss, emissive: emissive, glass: glass);
    faces.add(f);
    return [f];
  }

  /// A solid with four corners below ([b]) and four above ([t]) in the same order. Faces come back as
  /// `[bottom, top, side0, side1, side2, side3]`, side i running from corner i to i+1.
  List<Face> hexa(List<V3> b, List<V3> t, Color c, {double gloss = .5}) {
    var inside = const V3(0, 0, 0);
    for (final p in [...b, ...t]) {
      inside = inside + p;
    }
    inside = inside * (1 / 8);
    final out = <Face>[
      ...poly(b, c, inside, gloss: gloss),
      ...poly(t, c, inside, gloss: gloss),
      for (var i = 0; i < 4; i++) ...poly([b[i], b[(i + 1) % 4], t[(i + 1) % 4], t[i]], c, inside, gloss: gloss),
    ];
    return out;
  }

  /// An axis-aligned box. Sides: 0 rear (-z), 1 right (+x), 2 front (+z), 3 left (-x).
  List<Face> box(double x0, double x1, double y0, double y1, double z0, double z1, Color c, {double gloss = .5}) => hexa(
        [V3(x0, y0, z0), V3(x1, y0, z0), V3(x1, y0, z1), V3(x0, y0, z1)],
        [V3(x0, y1, z0), V3(x1, y1, z0), V3(x1, y1, z1), V3(x0, y1, z1)],
        c,
        gloss: gloss,
      );

  /// A round bar from [a] to [b] (a wheel when it is short and wide).
  List<Face> tube(V3 a, V3 b, double r0, double r1, Color c, {int sides = 8, bool caps = false, double gloss = .3, Color? capColor}) {
    final axis = (b - a).unit;
    final helper = axis.y.abs() < .9 ? const V3(0, 1, 0) : const V3(1, 0, 0);
    final u = axis.cross(helper).unit, w = axis.cross(u);
    V3 ring(V3 p, double r, int i) {
      final ang = i * 2 * math.pi / sides;
      return p + u * (math.cos(ang) * r) + w * (math.sin(ang) * r);
    }

    final mid = (a + b) * .5;
    final out = <Face>[];
    for (var i = 0; i < sides; i++) {
      out.addAll(poly([ring(a, r0, i), ring(a, r0, i + 1), ring(b, r1, i + 1), ring(b, r1, i)], c, mid, gloss: gloss));
    }
    if (caps) {
      out.addAll(poly([for (var i = 0; i < sides; i++) ring(a, r0, i)], capColor ?? c, b, gloss: gloss));
      out.addAll(poly([for (var i = 0; i < sides; i++) ring(b, r1, i)], capColor ?? c, a, gloss: gloss));
    }
    return out;
  }

  List<Face> sphere(V3 c, double r, Color col, {int seg = 8, int rings = 5, double gloss = .7}) {
    V3 at(int i, int j) {
      final th = math.pi * j / rings, ph = 2 * math.pi * i / seg;
      return c + V3(math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph)) * r;
    }

    final out = <Face>[];
    for (var j = 0; j < rings; j++) {
      for (var i = 0; i < seg; i++) {
        final q = [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)];
        out.addAll(j == 0 ? poly([q[0], q[2], q[3]], col, c, gloss: gloss) : j == rings - 1 ? poly([q[0], q[1], q[2]], col, c, gloss: gloss) : poly(q, col, c, gloss: gloss));
      }
    }
    return out;
  }

  /// A rectangle laid on a face: [u0, u1] x [v0, v1] of the quad [bl, br, tr, tl], lifted [off] metres out of it.
  List<Face> panel(V3 bl, V3 br, V3 tr, V3 tl, double u0, double u1, double v0, double v1, Color c, V3 inside, {double off = .012, double gloss = 0, bool emissive = false, bool glass = false}) {
    V3 pt(double u, double v) => (bl * (1 - u) + br * u) * (1 - v) + (tl * (1 - u) + tr * u) * v;
    final q = [pt(u0, v0), pt(u1, v0), pt(u1, v1), pt(u0, v1)];
    final n = (q[1] - q[0]).cross(q[2] - q[0]).unit;
    final mid = (q[0] + q[2]) * .5;
    final lift = n * (n.dot(mid - inside) >= 0 ? off : -off);
    return poly([for (final p in q) p + lift], c, inside, gloss: gloss, emissive: emissive, glass: glass);
  }
}

V3 _newell(List<V3> v) {
  var x = 0.0, y = 0.0, z = 0.0;
  for (var i = 0; i < v.length; i++) {
    final a = v[i], b = v[(i + 1) % v.length];
    x += (a.y - b.y) * (a.z + b.z);
    y += (a.z - b.z) * (a.x + b.x);
    z += (a.x - b.x) * (a.y + b.y);
  }
  return V3(x, y, z);
}

// ----------------------------------------------------------------------------------------------------------------------------
// Models
// ----------------------------------------------------------------------------------------------------------------------------

const _tire = Color(0xFF111113);
const _rim = Color(0xFF9AA1AB);
const _glass = Color(0xFF16232F);
const _dark = Color(0xFF1B1B20);
const _tail = Color(0xFFFF2A1A);

void _wheels(Mesh m, List<double> xs, List<double> zs, double r, double len, {int sides = 10}) {
  for (final x in xs) {
    for (final z in zs) {
      final fs = m.tube(V3(x - len / 2, r, z), V3(x + len / 2, r, z), r, r, _tire, sides: sides, caps: true, gloss: .1, capColor: _rim);
      for (final f in fs.sublist(fs.length - 2)) {
        f.gloss = .6;
      }
    }
  }
}

void _plateAndLights(Mesh m, V3 bl, V3 br, V3 tr, V3 tl, V3 inside, {double lightV0 = .5, double lightV1 = .8, double plateV0 = .08, double plateV1 = .34}) {
  for (final side in const [0, 1]) {
    final u0 = side == 0 ? .05 : .66, u1 = side == 0 ? .34 : .95;
    m.panel(bl, br, tr, tl, u0, u1, lightV0, lightV1, _tail, inside, emissive: true);
  }
  m.panel(bl, br, tr, tl, .38, .62, plateV0, plateV1, const Color(0xFFF2EFE2), inside, gloss: .1);
}

/// A passenger car. [v]: 0 sedan, 1 SUV, 2 hatchback. Origin: middle of the car on the road; it drives towards +z.
Mesh carMesh(int v, Color c) {
  final m = Mesh();
  final hw = v == 1 ? .98 : v == 2 ? .88 : .91;
  final half = v == 1 ? 2.35 : v == 2 ? 1.98 : 2.25;
  final y0 = v == 1 ? .34 : .3, y1 = v == 1 ? 1.0 : v == 2 ? .86 : .88;
  final shrink = .045;
  final lb = [V3(-hw, y0, -half), V3(hw, y0, -half), V3(hw, y0, half), V3(-hw, y0, half)];
  final lt = [V3(-hw + shrink, y1, -half + .05), V3(hw - shrink, y1, -half + .05), V3(hw - shrink, y1, half - .05), V3(-hw + shrink, y1, half - .05)];
  _wheels(m, [-hw + .1, hw - .1], v == 1 ? [-1.5, 1.5] : v == 2 ? [-1.25, 1.25] : [-1.4, 1.4], v == 1 ? .38 : v == 2 ? .3 : .32, .26);
  m.hexa(lb, lt, c, gloss: .6);
  final inside = V3(0, (y0 + y1) / 2, 0);
  _plateAndLights(m, lb[0], lb[1], lt[1], lt[0], inside, lightV0: v == 1 ? .3 : .5, lightV1: v == 1 ? .95 : .82);
  m.box(-hw - .02, hw + .02, .27, .52, -half - .07, -half + .06, _dark, gloss: .25); // bumper
  m.tube(V3(.55, .33, -half - .08), V3(.55, .33, -half + .2), .045, .045, const Color(0xFF2B2B30), sides: 6, caps: true, gloss: .5); // exhaust
  // cabin
  final cy1 = v == 1 ? 1.82 : v == 2 ? 1.5 : 1.43;
  final cb = v == 1
      ? [V3(-.9, y1, -2.25), V3(.9, y1, -2.25), V3(.9, y1, 1.0), V3(-.9, y1, 1.0)]
      : v == 2
          ? [V3(-.8, y1, -1.9), V3(.8, y1, -1.9), V3(.8, y1, .55), V3(-.8, y1, .55)]
          : [V3(-.8, y1, -1.3), V3(.8, y1, -1.3), V3(.8, y1, .8), V3(-.8, y1, .8)];
  final ct = v == 1
      ? [V3(-.84, cy1, -2.15), V3(.84, cy1, -2.15), V3(.84, cy1, .7), V3(-.84, cy1, .7)]
      : v == 2
          ? [V3(-.7, cy1, -1.7), V3(.7, cy1, -1.7), V3(.7, cy1, .05), V3(-.7, cy1, .05)]
          : [V3(-.64, cy1, -.78), V3(.64, cy1, -.78), V3(.64, cy1, .22), V3(-.64, cy1, .22)];
  m.hexa(cb, ct, c, gloss: .7);
  final cin = V3(0, (y1 + cy1) / 2, (cb[0].z + cb[2].z) / 2);
  final vv = v == 1 ? (.2, .82) : (.12, .86);
  for (var i = 0; i < 4; i++) {
    m.panel(cb[i], cb[(i + 1) % 4], ct[(i + 1) % 4], ct[i], i == 0 ? .1 : .06, i == 0 ? .9 : .94, vv.$1, vv.$2, _glass, cin, gloss: .9, glass: true, off: .014);
  }
  for (final sx in const [-1.0, 1.0]) {
    m.box(sx * (hw + .06) - .05, sx * (hw + .06) + .05, y1 + .05, y1 + .15, .45, .65, c, gloss: .5); // mirror
  }
  if (v == 1) {
    for (final sx in const [-1.0, 1.0]) {
      m.box(sx * .7 - .02, sx * .7 + .02, cy1, cy1 + .05, -2.0, .5, const Color(0xFF2A2A30), gloss: .5); // roof rails
    }
  }
  if (v == 2) m.box(-.62, .62, cy1 - .03, cy1 + .04, -1.9, -1.62, darken(c, .3), gloss: .5); // spoiler
  return m;
}

/// A truck: [v] 0 box container, 1 tanker. Origin: middle of the chassis on the road; it drives towards +z.
Mesh truckMesh(int v, Color c) {
  final m = Mesh();
  m.box(-.95, .95, .55, 1.05, -4.5, 4.7, const Color(0xFF26262A), gloss: .2);
  _wheels(m, [-1.05, 1.05], [-3.4, -2.4], .5, .32, sides: 12);
  _wheels(m, [-1.0, 1.0], [3.7], .5, .32, sides: 12);
  // cab
  m.box(-1.1, 1.1, 1.05, 3.0, 3.1, 4.8, darken(c, .25), gloss: .6);
  // rear beam, lights, plate, mud flaps
  m.box(-1.1, 1.1, .62, .92, -4.72, -4.5, _dark, gloss: .2);
  for (final sx in const [-1.0, 1.0]) {
    m.box(sx * 1.0 - .13, sx * 1.0 + .13, .66, .86, -4.745, -4.72, _tail, gloss: 0).forEach((f) => f.emissive = true);
    m.box(sx * 1.0 - .13, sx * 1.0 + .13, .5, .6, -4.745, -4.72, const Color(0xFFFFA11A), gloss: 0).forEach((f) => f.emissive = true);
    m.box(sx * .9 - .3, sx * .9 + .3, .2, .78, -3.95, -3.93, const Color(0xFF0C0C0E), gloss: 0);
  }
  m.box(-.3, .3, .64, .84, -4.76, -4.745, const Color(0xFFF2EFE2), gloss: .1);
  if (v == 0) {
    const x0 = -1.25, x1 = 1.25, y0 = 1.05, y1 = 3.75, z0 = -4.6, z1 = 3.0;
    m.box(x0, x1, y0, y1, z0, z1, c, gloss: .45);
    const inside = V3(0, 2.4, -1);
    // rear doors
    const bl = V3(x0, y0, z0), br = V3(x1, y0, z0), tr = V3(x1, y1, z0), tl = V3(x0, y1, z0);
    m.panel(bl, br, tr, tl, .494, .506, 0, 1, const Color(0xFF101014), inside, off: .01);
    for (final u in const [.1, .3, .7, .9]) {
      m.panel(bl, br, tr, tl, u - .008, u + .008, .03, .97, const Color(0xFFC3C8CE), inside, off: .02, gloss: .8);
      m.panel(bl, br, tr, tl, u - .02, u + .02, .46, .5, const Color(0xFF50555C), inside, off: .03, gloss: .4);
    }
    for (var i = 0; i < 14; i++) {
      m.panel(bl, br, tr, tl, i / 14, (i + 1) / 14, .015, .05, i.isEven ? const Color(0xFFE53A2C) : Colors.white, inside, off: .015);
    }
    // ribs along both sides
    for (var i = 1; i < 15; i++) {
      final u = i / 15;
      m.panel(V3(x1, y0, z0), V3(x1, y0, z1), V3(x1, y1, z1), V3(x1, y1, z0), u - .004, u + .004, .04, .96, darken(c, .3), inside, off: .015);
      m.panel(V3(x0, y0, z1), V3(x0, y0, z0), V3(x0, y1, z0), V3(x0, y1, z1), u - .004, u + .004, .04, .96, darken(c, .3), inside, off: .015);
    }
  } else {
    final silver = const Color(0xFFD3D8DE);
    m.tube(const V3(0, 2.2, -4.5), const V3(0, 2.2, 3.0), 1.2, 1.2, silver, sides: 14, caps: true, gloss: .95);
    for (final z in const [-4.1, -1.9, .4]) {
      m.tube(V3(0, 2.2, z), V3(0, 2.2, z + .3), 1.215, 1.215, c, sides: 14, gloss: .7);
    }
    // hazard diamond and manhole on the rear cap
    const zc = -4.53;
    m.poly([const V3(0, 1.65, zc), const V3(.55, 2.2, zc), const V3(0, 2.75, zc), const V3(-.55, 2.2, zc)], const Color(0xFFE53A2C), const V3(0, 2.2, 0), gloss: .3);
    m.poly([const V3(0, 1.95, zc - .01), const V3(.3, 2.2, zc - .01), const V3(0, 2.45, zc - .01), const V3(-.3, 2.2, zc - .01)], Colors.white, const V3(0, 2.2, 0));
    m.box(-1.0, 1.0, 1.05, 1.3, -4.4, 2.9, const Color(0xFF2A2A30), gloss: .3);
  }
  return m;
}

/// The player's sports bike with its rider, seen from behind. Origin: ground, middle of the wheelbase; it faces +z.
Mesh bikeMesh({bool crashed = false}) {
  final m = Mesh();
  Color t(Color c) => crashed ? Color.lerp(c, const Color(0xFF7A7A7A), .75)! : c;
  final body = t(const Color(0xFFD93025)), leather = t(const Color(0xFF1C2233)), accent = t(const Color(0xFFFFC21A));
  final metal = t(const Color(0xFFBCC2CA)), black = t(const Color(0xFF15161B)), helmet = t(const Color(0xFFFFC21A));
  // wheels and fork
  for (final z in const [-.72, .72]) {
    final fs = m.tube(V3(-.1, .33, z), V3(.1, .33, z), .33, .33, t(_tire), sides: 14, caps: true, gloss: .1, capColor: t(_rim));
    for (final f in fs.sublist(fs.length - 2)) {
      f.gloss = .6;
    }
  }
  for (final sx in const [-1.0, 1.0]) {
    m.tube(V3(sx * .1, .33, .72), V3(sx * .08, 1.0, .5), .028, .03, metal, sides: 6, gloss: .9);
    m.tube(V3(sx * .2, .4, -.95), V3(sx * .17, .5, -.35), .068, .068, metal, sides: 8, caps: true, gloss: .9, capColor: black); // exhaust can
    m.box(sx * .14 - .02, sx * .14 + .02, .28, .38, -.75, -.1, t(const Color(0xFF30343C)), gloss: .5); // swing arm
  }
  m.box(-.1, .1, .62, .7, .5, 1.0, body, gloss: .7); // front fender
  m.box(-.2, .2, .22, .6, -.3, .35, t(const Color(0xFF2B2E36)), gloss: .5); // engine
  // tail, seat, tank
  final tail = m.hexa(
    [const V3(-.16, .62, -1.0), const V3(.16, .62, -1.0), const V3(.17, .62, -.2), const V3(-.17, .62, -.2)],
    [const V3(-.1, .98, -.95), const V3(.1, .98, -.95), const V3(.14, .86, -.25), const V3(-.14, .86, -.25)],
    body,
    gloss: .85,
  );
  tail[2].color = body;
  m.panel(const V3(-.16, .62, -1.0), const V3(.16, .62, -1.0), const V3(.1, .98, -.95), const V3(-.1, .98, -.95), .1, .9, .08, .26, const Color(0xFFFF2A1A), const V3(0, .8, -.5), emissive: true, off: .012);
  m.box(-.1, .1, .56, .64, -1.04, -1.0, t(const Color(0xFFF2EFE2)), gloss: .1); // number plate
  m.box(-.14, .14, .84, .92, -.7, -.05, black, gloss: .3); // seat
  m.hexa(
    [const V3(-.19, .74, -.18), const V3(.19, .74, -.18), const V3(.17, .74, .5), const V3(-.17, .74, .5)],
    [const V3(-.14, 1.02, -.1), const V3(.14, 1.02, -.1), const V3(.12, .96, .46), const V3(-.12, .96, .46)],
    body,
    gloss: .9,
  );
  m.poly([const V3(-.21, .98, .5), const V3(.21, .98, .5), const V3(.14, 1.32, .64), const V3(-.14, 1.32, .64)], t(const Color(0xFF486A8C)), const V3(0, 1.1, 1.6), gloss: .9, glass: true); // screen
  m.tube(const V3(-.4, 1.06, .5), const V3(.4, 1.06, .5), .02, .02, black, sides: 6, gloss: .3); // handlebar
  for (final sx in const [-1.0, 1.0]) {
    m.sphere(V3(sx * .43, 1.2, .5), .055, body, seg: 6, rings: 3);
  }
  // rider
  final torso = m.hexa(
    [const V3(-.19, 1.0, -.42), const V3(.19, 1.0, -.42), const V3(.19, 1.0, -.02), const V3(-.19, 1.0, -.02)],
    [const V3(-.27, 1.4, .04), const V3(.27, 1.4, .04), const V3(.26, 1.4, .34), const V3(-.26, 1.4, .34)],
    leather,
    gloss: .45,
  );
  for (final f in torso) {
    f.color = leather;
  }
  const bl = V3(-.19, 1.0, -.42), br = V3(.19, 1.0, -.42), tr = V3(.27, 1.4, .04), tl = V3(-.27, 1.4, .04);
  const inn = V3(0, 1.2, .0);
  m.panel(bl, br, tr, tl, .22, .78, .12, .85, body, inn, gloss: .8, off: .02); // aero hump
  m.panel(bl, br, tr, tl, .05, .95, .46, .52, t(const Color(0xFFD8E3EA)), inn, gloss: .3, off: .03); // reflective band
  for (final sx in const [-1.0, 1.0]) {
    final sh = V3(sx * .27, 1.36, .18);
    m.sphere(sh, .1, body, seg: 6, rings: 4, gloss: .6);
    final el = V3(sx * .36, 1.18, .3), hand = V3(sx * .35, 1.06, .5);
    m.tube(sh, el, .065, .055, leather, sides: 6, gloss: .4);
    m.tube(el, hand, .055, .045, leather, sides: 6, gloss: .4);
    m.sphere(hand, .06, black, seg: 6, rings: 3, gloss: .5);
    // legs
    final hip = V3(sx * .17, .95, -.2), knee = V3(sx * .3, .82, .28), boot = V3(sx * .25, .42, .02);
    m.tube(hip, knee, .1, .08, leather, sides: 6, gloss: .4);
    m.tube(knee, boot, .075, .058, leather, sides: 6, gloss: .4);
    m.sphere(V3(sx * .37, .82, .3), .045, accent, seg: 6, rings: 3, gloss: .3);
    m.box(sx * .25 - .05, sx * .25 + .05, .3, .42, -.1, .1, black, gloss: .5);
  }
  m.box(-.2, .2, .8, 1.0, -.5, -.1, leather, gloss: .4); // hips
  // helmet with a racing stripe
  final hf = m.sphere(const V3(0, 1.53, .36), .155, helmet, seg: 10, rings: 6, gloss: .85);
  for (final f in hf) {
    var cx = 0.0;
    for (final p in f.v) {
      cx += p.x;
    }
    cx /= f.v.length;
    if (cx.abs() < .035) f.color = t(const Color(0xFF16305A));
  }
  m.box(-.1, .1, 1.46, 1.5, .14, .19, black, gloss: .3); // neck roll
  m.box(-.04, .04, 1.62, 1.68, .15, .24, darken(helmet, .3), gloss: .5); // rear spoiler
  return m;
}

Color dim(Color c, double k) => Color.fromARGB((c.a * 255).round(), (c.r * 255 * k).round().clamp(0, 255), (c.g * 255 * k).round().clamp(0, 255), (c.b * 255 * k).round().clamp(0, 255));

Color lightenC(Color c, double t) => lighten(c, t);
