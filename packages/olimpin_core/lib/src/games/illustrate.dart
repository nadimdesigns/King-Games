import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'mesh3d.dart';
import 'render3d.dart' show darken, lighten;

// =====================================================================================================================
// Premium 3D illustrations for the lobby, built from the same mesh kit as the games and drawn once into a picture.
// No image files: this ships in a code patch.
// =====================================================================================================================

/// Placement of a mesh: scale, then roll (z), pitch (x), yaw (y), then move.
class Tr {
  const Tr({this.t = const V3(0, 0, 0), this.yaw = 0, this.pitch = 0, this.roll = 0, this.s = 1});
  final V3 t;
  final double yaw, pitch, roll, s;

  V3 apply(V3 p) {
    final q = p * s;
    final cr = math.cos(roll), sr = math.sin(roll);
    final x = q.x * cr - q.y * sr, y = q.x * sr + q.y * cr;
    final cp = math.cos(pitch), sp = math.sin(pitch);
    final y2 = y * cp - q.z * sp, z2 = y * sp + q.z * cp;
    final cy = math.cos(yaw), sy = math.sin(yaw);
    return V3(x * cy + z2 * sy + t.x, y2 + t.y, -x * sy + z2 * cy + t.z);
  }
}

/// One thing in a picture. Items on a lower [layer] are painted first; inside a layer the faces of all items are sorted together,
/// unless the item is [atomic] (a piece, a ball, a card): then it is sorted as one body and its decals go on top of it.
class Item {
  Item(this.mesh, {this.tr = const Tr(), this.layer = 1, this.atomic = true});
  final Mesh mesh;
  final Tr tr;
  final int layer;
  final bool atomic;
}

class _Pf {
  _Pf(this.f, this.pts, this.n, this.c, this.d, this.decal);
  final Face f;
  final List<V3> pts;
  final V3 n, c;
  final double d;
  final bool decal;
}

class _Group {
  _Group(this.layer, this.d);
  final int layer;
  final double d;
  final List<_Pf> solid = [], decals = [];
}

final Map<String, TextPainter> _tps = {};
TextPainter _tp(String text, Color color) => _tps.putIfAbsent('$text${color.toARGB32()}', () => TextPainter(text: TextSpan(text: text, style: TextStyle(color: color, fontFamily: 'Poppins', fontSize: 100, fontWeight: FontWeight.w800, height: 1)), textDirection: TextDirection.ltr)..layout());

/// Draws [items] seen from the direction ([az], [el]) so that the whole picture fills the square [size], leaving [pad].
void paintIllustration(Canvas canvas, double size, List<Item> items, {double az = .5, double el = .5, double dist = 26, double pad = .07, double shadow = .55, V3? aim}) {
  // transform everything into world space once
  final groups = <_Group>[];
  final all = <V3>[];
  var minY = 1e9;
  var mnx = 1e9, mxx = -1e9, mnz = 1e9, mxz = -1e9;
  final per = <(Item, List<(Face, List<V3>, bool)>)>[];
  for (final it in items) {
    final fs = <(Face, List<V3>, bool)>[];
    for (final f in it.mesh.faces) {
      fs.add((f, [for (final p in f.v) it.tr.apply(p)], false));
    }
    for (final f in it.mesh.decals) {
      fs.add((f, [for (final p in f.v) it.tr.apply(p)], true));
    }
    for (final e in fs) {
      for (final p in e.$2) {
        all.add(p);
        minY = math.min(minY, p.y);
        mnx = math.min(mnx, p.x);
        mxx = math.max(mxx, p.x);
        mnz = math.min(mnz, p.z);
        mxz = math.max(mxz, p.z);
      }
    }
    per.add((it, fs));
  }
  if (all.isEmpty) return;
  var cx = 0.0, cz = 0.0, hi = -1e9;
  for (final p in all) {
    cx += p.x;
    cz += p.z;
    hi = math.max(hi, p.y);
  }
  final target = aim ?? V3(cx / all.length, (minY + hi) / 2, cz / all.length);
  final dir = V3(math.sin(az) * math.cos(el), math.sin(el), -math.cos(az) * math.cos(el));
  final eye = target + dir * dist;
  final fwd = (target - eye).unit;
  final right = const V3(0, 1, 0).cross(fwd).unit;
  final up = fwd.cross(right);
  Offset proj(V3 p, [double f = 1]) {
    final d = p - eye;
    final z = d.dot(fwd);
    return Offset(d.dot(right) / z * f, -d.dot(up) / z * f);
  }

  // fit
  var x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
  for (final p in all) {
    final o = proj(p);
    x0 = math.min(x0, o.dx);
    x1 = math.max(x1, o.dx);
    y0 = math.min(y0, o.dy);
    y1 = math.max(y1, o.dy);
  }
  final k = size * (1 - 2 * pad) / math.max(x1 - x0, y1 - y0);
  final ox = size / 2 - (x0 + x1) / 2 * k, oy = size / 2 - (y0 + y1) / 2 * k;
  Offset scr(V3 p) {
    final o = proj(p);
    return Offset(o.dx * k + ox, o.dy * k + oy);
  }

  // ground shadow
  if (shadow > 0) {
    final pts = <Offset>[];
    final rx = (mxx - mnx) / 2 * 1.02, rz = (mxz - mnz) / 2 * 1.02, mx = (mxx + mnx) / 2, mz = (mxz + mnz) / 2;
    for (var i = 0; i < 40; i++) {
      final a = i * 2 * math.pi / 40;
      pts.add(scr(V3(mx + math.cos(a) * rx + rx * .12, minY, mz + math.sin(a) * rz + rz * .1)));
    }
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), Paint()
      ..color = Color.fromARGB((shadow * 255).round(), 0, 0, 0)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * .035));
  }

  final l = const V3(-.36, .72, -.6).unit;
  final warm = const Color(0xFFFFF1DC);
  for (final (it, fs) in per) {
    final g = _Group(it.layer, 0);
    for (final e in fs) {
      final f = e.$1, pts = e.$2;
      final nr = _newellN(pts);
      if (nr.length < 1e-9) continue;
      final n = nr.unit;
      var ax = 0.0, ay = 0.0, az2 = 0.0;
      for (final p in pts) {
        ax += p.x;
        ay += p.y;
        az2 += p.z;
      }
      final c = V3(ax / pts.length, ay / pts.length, az2 / pts.length);
      final ev = eye - c;
      if (n.dot(ev) <= 0) continue;
      (e.$3 ? g.decals : g.solid).add(_Pf(f, pts, n, c, ev.dot(ev), e.$3));
    }
    if (g.solid.isEmpty && g.decals.isEmpty) continue;
    var sx = 0.0, sy = 0.0, sz = 0.0, cnt = 0;
    for (final pf in g.solid) {
      sx += pf.c.x;
      sy += pf.c.y;
      sz += pf.c.z;
      cnt++;
    }
    final mid = cnt == 0 ? target : V3(sx / cnt, sy / cnt, sz / cnt);
    final gg = _Group(it.layer, (eye - mid).dot(eye - mid));
    gg.solid.addAll(g.solid);
    gg.decals.addAll(g.decals);
    if (it.atomic) {
      groups.add(gg);
    } else {
      // merge into the shared pool of its layer
      var pool = groups.where((q) => q.layer == it.layer && q.d < 0).firstOrNull;
      if (pool == null) {
        pool = _Group(it.layer, -1);
        groups.add(pool);
      }
      pool.solid.addAll(g.solid);
      pool.decals.addAll(g.decals);
    }
  }
  groups.sort((a, b) {
    if (a.layer != b.layer) return a.layer.compareTo(b.layer);
    if (a.d < 0 && b.d >= 0) return -1;
    if (b.d < 0 && a.d >= 0) return 1;
    return b.d.compareTo(a.d);
  });

  final fill = Paint();
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .9
    ..strokeJoin = StrokeJoin.round;
  void draw(_Pf pf) {
    final f = pf.f;
    Color col;
    if (f.emissive) {
      col = lighten(f.color, .1);
    } else {
      final diff = math.max(0.0, pf.n.dot(l));
      final hemi = .5 + .5 * pf.n.y;
      final kk = .52 + .14 * hemi + .62 * diff;
      final b = f.color;
      var r = b.r * kk * (.8 + .2 * warm.r), g = b.g * kk * (.8 + .2 * warm.g), bl = b.b * kk * (.8 + .2 * warm.b);
      if (f.gloss > 0 && !pf.decal) {
        final view = (eye - pf.c).unit;
        final hv = (l + view).unit;
        final sp = math.pow(math.max(0.0, pf.n.dot(hv)), f.glass ? 24 : 44).toDouble() * f.gloss * .85;
        final rim = math.pow(1 - math.max(0.0, pf.n.dot(view)), 3).toDouble() * f.gloss * .22;
        r += sp + rim * .7;
        g += sp + rim * .85;
        bl += sp + rim;
      }
      col = Color.from(alpha: 1, red: r.clamp(0.0, 1.0), green: g.clamp(0.0, 1.0), blue: bl.clamp(0.0, 1.0));
    }
    final pts = [for (final p in pf.pts) scr(p)];
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    path.close();
    if (f.text == null) {
      fill.color = col;
      canvas.drawPath(path, fill);
      stroke.color = col;
      canvas.drawPath(path, stroke);
    }
    if (f.text != null && pts.length == 4) {
      final tp = _tp(f.text!, f.textColor);
      final bl = f.flipped ? pf.pts[3] : pf.pts[0], br = f.flipped ? pf.pts[2] : pf.pts[1], tl = f.flipped ? pf.pts[0] : pf.pts[3];
      final fw = (br - bl).length, fh = (tl - bl).length;
      final kt = math.min(fh / tp.height, fw * .92 / tp.width);
      final tw = tp.width * kt;
      final u0 = (fw - tw) / 2 / fw;
      // map text pixel space onto the quad: x along bottom edge, y downwards from the top edge
      final pb = f.flipped ? pts[3] : pts[0], pr = f.flipped ? pts[2] : pts[1], pl = f.flipped ? pts[0] : pts[3];
      final ux = (pr - pb) / 1.0, vy = (pl - pb) / 1.0; // full width / full height vectors on screen
      final th = tp.height * kt, v0 = 1 - (fh - th) / 2 / fh;
      final sxx = kt / fw, syy = kt / fh;
      canvas.save();
      canvas.transform(Float64List.fromList([
        ux.dx * sxx, ux.dy * sxx, 0, 0,
        -vy.dx * syy, -vy.dy * syy, 0, 0,
        0, 0, 1, 0,
        pb.dx + ux.dx * u0 + vy.dx * v0, pb.dy + ux.dy * u0 + vy.dy * v0, 0, 1,
      ]));
      tp.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  for (final gr in groups) {
    gr.solid.sort((a, b) => b.d.compareTo(a.d));
    for (final pf in gr.solid) {
      draw(pf);
    }
    // decals keep their own order: bigger shapes first, text last
    gr.decals.sort((a, b) => (a.f.text != null ? 1 : 0).compareTo(b.f.text != null ? 1 : 0));
    for (final pf in gr.decals) {
      draw(pf);
    }
  }
}

V3 _newellN(List<V3> v) {
  var x = 0.0, y = 0.0, z = 0.0;
  for (var i = 0; i < v.length; i++) {
    final a = v[i], b = v[(i + 1) % v.length];
    x += (a.y - b.y) * (a.z + b.z);
    y += (a.z - b.z) * (a.x + b.x);
    z += (a.x - b.x) * (a.y + b.y);
  }
  return V3(x, y, z);
}

// =====================================================================================================================
// Shapes
// =====================================================================================================================
const _white = Color(0xFFF7F3EA);

/// A flat round disc standing on y = [y], [h] tall.
List<Face> disc(Mesh m, double x, double y, double z, double r, double h, Color c, {Color? top, double gloss = .5, int sides = 20}) =>
    m.tube(V3(x, y, z), V3(x, y + h, z), r, r, c, sides: sides, caps: true, gloss: gloss, capColor: top);

/// A disc whose axis points along z (a target face, a wheel).
List<Face> discZ(Mesh m, double x, double y, double z, double r, double d, Color c, {double gloss = .5, int sides = 28}) => m.tube(V3(x, y, z), V3(x, y, z + d), r, r, c, sides: sides, caps: true, gloss: gloss);

List<V3> _heart(double cx, double cz, double s, {double y = 0, bool flip = false}) {
  final out = <V3>[];
  for (var i = 0; i < 28; i++) {
    final t = i * 2 * math.pi / 28;
    final x = 16 * math.pow(math.sin(t), 3).toDouble();
    final z = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t);
    out.add(V3(cx + x * s, y, cz + (flip ? -z : z) * s));
  }
  return out;
}

List<V3> _diamond(double cx, double cz, double s, double y) => [V3(cx, y, cz + 1.3 * s), V3(cx + s, y, cz), V3(cx, y, cz - 1.3 * s), V3(cx - s, y, cz)];

/// A playing card standing on its bottom edge at the origin, face towards the camera (-z). 1 wide, 1.45 tall.
Mesh cardMesh({required String rank, required String suit, required Color ink, Color back = const Color(0xFFF8F6F0), bool big = true}) {
  final m = Mesh();
  m.box(-.5, .5, 0, 1.45, -.02, .02, back, gloss: .55);
  const zf = -.024;
  final inside = const V3(0, .7, .1);
  // corner rank and a small suit under it
  m.decal([const V3(-.44, 1.08, zf), const V3(-.14, 1.08, zf), const V3(-.14, 1.4, zf), const V3(-.44, 1.4, zf)], ink, inside, text: rank, textColor: ink);
  m.decal([const V3(.14, .05, zf), const V3(.44, .05, zf), const V3(.44, .37, zf), const V3(.14, .37, zf)], ink, inside, text: rank, textColor: ink);
  // big suit in the middle
  List<V3> toCard(List<V3> pts, double cx, double cy, double s) => [for (final p in pts) V3(cx + p.x * s, cy + p.z * s, zf)];
  switch (suit) {
    case 'H':
      m.decal(toCard(_heart(0, 0, 1), 0, .72, .021), ink, inside);
    case 'D':
      m.decal([for (final p in _diamond(0, 0, 1, 0)) V3(p.x * .3, .72 + p.z * .3, zf)], ink, inside);
    case 'S':
      m.decal(toCard(_heart(0, 0, 1, flip: true), 0, .65, .02), ink, inside);
      m.decal([const V3(-.05, .5, zf), const V3(.05, .5, zf), const V3(.1, .3, zf), const V3(-.1, .3, zf)], ink, inside);
    default:
      for (final o in const [(0.0, .93), (-.17, .68), (.17, .68)]) {
        m.decal([for (var i = 0; i < 16; i++) V3(o.$1 + math.cos(i * math.pi / 8) * .15, o.$2 + math.sin(i * math.pi / 8) * .15, zf)], ink, inside);
      }
      m.decal([const V3(-.04, .8, zf), const V3(.04, .8, zf), const V3(.08, .42, zf), const V3(-.08, .42, zf)], ink, inside);
  }
  return m;
}

Mesh pieceMesh(String kind, Color c) {
  final m = Mesh();
  switch (kind) {
    case 'pawn':
      m.lathe([(0, 0), (.62, 0), (.66, .08), (.58, .2), (.3, .45), (.24, .85), (.44, .95), (.46, 1.03), (.28, 1.1), (0, 1.1)], c, sides: 20);
      m.sphere(const V3(0, 1.38, 0), .36, c, seg: 14, rings: 8);
    case 'rook':
      m.lathe([(0, 0), (.75, 0), (.8, .1), (.7, .24), (.45, .45), (.42, 1.15), (.62, 1.25), (.62, 1.75), (0, 1.75)], c, sides: 20);
      for (final a in const [0.0, 1.57, 3.14, 4.71]) {
        m.box(math.cos(a) * .46 - .17, math.cos(a) * .46 + .17, 1.75, 1.98, math.sin(a) * .46 - .17, math.sin(a) * .46 + .17, c, gloss: .6);
      }
    case 'queen':
      m.lathe([(0, 0), (.78, 0), (.82, .1), (.72, .24), (.42, .5), (.32, 1.3), (.5, 1.42), (.56, 1.55), (.4, 1.62), (.58, 1.9), (0, 1.9)], c, sides: 20);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        m.sphere(V3(math.cos(a) * .46, 1.95, math.sin(a) * .46), .11, c, seg: 8, rings: 4);
      }
      m.sphere(const V3(0, 2.15, 0), .17, c, seg: 10, rings: 6);
    default: // king
      m.lathe([(0, 0), (.8, 0), (.84, .1), (.74, .24), (.44, .5), (.34, 1.35), (.52, 1.48), (.58, 1.62), (.42, 1.7), (.6, 2.0), (0, 2.0)], c, sides: 20);
      m.box(-.09, .09, 2.0, 2.55, -.09, .09, c, gloss: .7);
      m.box(-.27, .27, 2.22, 2.38, -.09, .09, c, gloss: .7);
  }
  return m;
}

Mesh ballMesh(double r, {Color c = _white, Color patch = const Color(0xFF23262E)}) {
  final m = Mesh();
  const seg = 64, rings = 44;
  V3 at(int i, int j) {
    final th = math.pi * j / rings, ph = 2 * math.pi * i / seg;
    return V3(math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph));
  }

  for (var j = 0; j < rings; j++) {
    for (var i = 0; i < seg; i++) {
      final q = [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)];
      final pts = [for (final p in (j == 0 ? [q[0], q[2], q[3]] : j == rings - 1 ? [q[0], q[1], q[2]] : q)) p * r];
      m.polyN(pts, c, (q[0] + q[2]) * .5, gloss: .9);
    }
  }
  // the black patches are smooth rounded pentagons laid on the white ball, at the twelve corners of an icosahedron
  final t = (1 + math.sqrt(5)) / 2;
  final dirs = <V3>[
    for (final a in const [-1.0, 1.0])
      for (final b in const [-1.0, 1.0]) ...[V3(0, a, b * t).unit, V3(a, b * t, 0).unit, V3(b * t, 0, a).unit],
  ];
  for (final d in dirs) {
    final helper = d.y.abs() < .9 ? const V3(0, 1, 0) : const V3(1, 0, 0);
    final u = d.cross(helper).unit, v = d.cross(u);
    for (final grow in const [(1.0, 1.0035), (.93, 1.006)]) {
      final pts = <V3>[];
      for (var k = 0; k < 60; k++) {
        final phi = k * 2 * math.pi / 60;
        final ang = .34 * grow.$1 * (1 + .065 * math.cos(5 * phi));
        pts.add((d * math.cos(ang) + (u * math.cos(phi) + v * math.sin(phi)) * math.sin(ang)) * (r * grow.$2));
      }
      m.decal(pts, grow.$1 == 1.0 ? darken(c, .35) : patch, d * (r * .5));
    }
  }
  return m;
}

Mesh heartMesh(Color c) {
  final m = Mesh();
  const n = 40, rings = 9;
  V3 pt(int i, int j, double side) {
    final t = i * 2 * math.pi / n;
    final x = 16 * math.pow(math.sin(t), 3).toDouble();
    final y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t);
    final k = j / rings; // 0 = outline, 1 = middle
    final z = 7.5 * math.sqrt(math.max(0.0, 1 - (1 - k) * (1 - k)));
    final cy0 = 2.0, s = 1 - k * .985;
    return V3(x * s * .1, ((y - cy0) * s + cy0 + 1) * .1, side * z * .1);
  }

  const mid = V3(0, .3, 0);
  for (var j = 0; j < rings; j++) {
    for (var i = 0; i < n; i++) {
      for (final side in const [-1.0, 1.0]) {
        final q = [pt(i, j, side), pt(i + 1, j, side), pt(i + 1, j + 1, side), pt(i, j + 1, side)];
        final cen = (q[0] + q[1] + q[2] + q[3]) * .25;
        m.polyN(j == rings - 1 ? [q[0], q[1], q[2]] : q, side < 0 ? c : darken(c, .2), cen - mid, gloss: .95);
      }
    }
  }
  return m;
}

// =====================================================================================================================
// Scenes
// =====================================================================================================================
const _wood = Color(0xFF8A5530), _woodDark = Color(0xFF5A331A);

List<Item> _scene(String id) {
  switch (id) {
    case 'carrom':
      return _carrom();
    case 'chess':
      return _chess();
    case 'cricket':
      return _cricket();
    case 'penalty':
      return _penalty();
    case 'billiard':
      return _billiard();
    case 'moto':
      return _moto();
    case 'cards':
      return _cards();
    case 'marriage29':
      return _marriage();
    case 'archery':
      return _archery();
    case 'bounce':
      return _bounce();
    case 'i_chess':
      return [Item(pieceMesh('king', const Color(0xFFF4E6C6)), tr: const Tr(yaw: .4, s: 1.05))];
    case 'i_carrom':
      return _carromIcon();
    case 'i_cricket':
      return [
        Item(_bat(), tr: const Tr(t: V3(-.5, 0, 0), roll: -.55, pitch: -.12, yaw: .25, s: 1)),
        Item(_cricketBall(), tr: const Tr(t: V3(1.55, .5, .7), roll: .5, yaw: .3, s: 1.5)),
      ];
    case 'i_penalty':
      return [Item(ballMesh(1), tr: const Tr(yaw: .6))];
    case 'i_billiard':
      return [Item(_stripedBall(), tr: const Tr(yaw: -.2, pitch: .08))];
    case 'i_moto':
      return [Item(bikeMesh(), tr: const Tr(yaw: .5, s: 1.4))];
    case 'i_archery':
      return [
        Item(_archeryTarget(), tr: const Tr(pitch: -.12, yaw: .22), layer: 1),
        Item(_arrow(), tr: const Tr(t: V3(.35, .3, -.15), pitch: -.2, yaw: .1, s: 1.05), layer: 2),
        Item(_arrow(), tr: const Tr(t: V3(-.7, .75, -.15), pitch: -.2, yaw: -.1, s: 1.05), layer: 2),
      ];
    case 'i_cards':
      return _cards();
    case 'i_marriage29':
      return _marriage();
    case 'i_bounce':
      return _bounce();
    case 'cat_popular':
      return [];
    case 'cat_favorites':
      return [Item(heartMesh(const Color(0xFFFF3B6B)), tr: const Tr(yaw: -.35, pitch: .1))];
    case 'cat_board':
      return [Item(pieceMesh('king', const Color(0xFFF4E6C6)), tr: const Tr(yaw: .4))];
    case 'cat_sports':
      return [Item(ballMesh(1), tr: const Tr(yaw: .6))];
    case 'cat_arcade':
      return _pad();
    default:
      return [];
  }
}

Item layerItem(Mesh m, int layer) => Item(m, layer: layer, atomic: false);

List<Item> _carrom() {
  final frame = Mesh()..box(-3.1, 3.1, 0, .42, -3.1, 3.1, _wood, gloss: .7);
  final surf = Mesh()..box(-2.7, 2.7, .42, .47, -2.7, 2.7, const Color(0xFFF1DDB0), gloss: .35);
  final marks = Mesh();
  for (final p in const [(-2.5, -2.5), (2.5, -2.5), (-2.5, 2.5), (2.5, 2.5)]) {
    disc(marks, p.$1, .47, p.$2, .32, .012, const Color(0xFF0E0C0B), gloss: .2);
  }
  disc(marks, 0, .47, 0, 1.02, .008, const Color(0xFFB5472F), gloss: .1, sides: 32);
  disc(marks, 0, .478, 0, .94, .008, const Color(0xFFF1DDB0), gloss: .35, sides: 32);
  marks.box(-1.8, 1.8, .47, .478, -2.28, -2.2, const Color(0xFF7A4A2A), gloss: .1);
  marks.box(-1.8, 1.8, .47, .478, 2.2, 2.28, const Color(0xFF7A4A2A), gloss: .1);
  final items = <Item>[layerItem(frame, 0), layerItem(surf, 1), layerItem(marks, 2)];
  Mesh coin(Color c, Color top) {
    final m = Mesh();
    disc(m, 0, 0, 0, .22, .1, c, top: top, gloss: .85);
    disc(m, 0, .1, 0, .14, .012, darken(top, .12), gloss: .6);
    return m;
  }

  final white = coin(const Color(0xFFEFE8D6), const Color(0xFFFFFBF0)), black = coin(const Color(0xFF1B1C20), const Color(0xFF3A3C44));
  items.add(Item(coin(const Color(0xFFC62828), const Color(0xFFE53935)), tr: const Tr(t: V3(0, .478, 0)), layer: 3));
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3;
    items.add(Item(i.isEven ? white : black, tr: Tr(t: V3(math.cos(a) * .46, .478, math.sin(a) * .46)), layer: 3));
  }
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi / 6 + .26;
    items.add(Item(i.isEven ? black : white, tr: Tr(t: V3(math.cos(a) * .92, .478, math.sin(a) * .92)), layer: 3));
  }
  final striker = Mesh();
  disc(striker, 0, 0, 0, .36, .14, const Color(0xFF2E72DE), top: const Color(0xFF6AA6FF), gloss: .9);
  disc(striker, 0, .14, 0, .22, .014, const Color(0xFFD8E8FF), gloss: .7);
  items.add(Item(striker, tr: const Tr(t: V3(.8, .478, -1.9)), layer: 3));
  return items;
}

/// A tall stack of carrom men with the striker leaning on it.
List<Item> _carromIcon() {
  Mesh coin(Color c, Color top) {
    final m = Mesh();
    disc(m, 0, 0, 0, .9, .34, c, top: top, gloss: .85);
    disc(m, 0, .34, 0, .58, .03, darken(top, .12), gloss: .6);
    return m;
  }

  final striker = Mesh();
  disc(striker, 0, 0, 0, 1.25, .46, const Color(0xFF2E72DE), top: const Color(0xFF6AA6FF), gloss: .9);
  disc(striker, 0, .46, 0, .76, .04, const Color(0xFFD8E8FF), gloss: .7);
  return [
    Item(striker, tr: const Tr(t: V3(.7, 0, .3))),
    Item(coin(const Color(0xFF1B1C20), const Color(0xFF3A3C44)), tr: const Tr(t: V3(-.7, 0, -.35))),
    Item(coin(const Color(0xFFEFE8D6), const Color(0xFFFFFBF0)), tr: const Tr(t: V3(-.7, .34, -.35))),
    Item(coin(const Color(0xFF1B1C20), const Color(0xFF3A3C44)), tr: const Tr(t: V3(-.7, .68, -.35))),
    Item(coin(const Color(0xFFC62828), const Color(0xFFE53935)), tr: const Tr(t: V3(-.7, 1.02, -.35))),
  ];
}

/// A striped pool ball (the yellow 9): white, with a coloured band around it, and a white disc with the number on the band.
/// Built from finely cut rings that follow the band, so its edges are crisp and the surface smooth, whatever the picture size.
Mesh _stripedBall({Color stripe = const Color(0xFFF4B400), String number = '9'}) {
  const seg = 220, rings = 148, halfBand = .62, tilt = .5;
  const white = Color(0xFFFAF8F2);
  final ct = math.cos(tilt), st = math.sin(tilt);
  // the band's axis leans over, so the stripe runs across the ball at a slant (rotate about z)
  V3 at(int i, int j) {
    final th = math.pi * j / rings, ph = 2 * math.pi * i / seg;
    final x = math.sin(th) * math.cos(ph), y = math.cos(th), z = math.sin(th) * math.sin(ph);
    return V3(x * ct + y * st, -x * st + y * ct, z);
  }

  final m = Mesh();
  const c = V3(0, 0, 0);
  for (var j = 0; j < rings; j++) {
    final lat = math.pi / 2 - math.pi * (j + .5) / rings; // the ring's latitude about the band's axis
    final col = lat.abs() < halfBand ? stripe : white;
    for (var i = 0; i < seg; i++) {
      final q = [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)];
      if (j == 0) {
        m.poly([q[0], q[2], q[3]], col, c, gloss: 1);
      } else if (j == rings - 1) {
        m.poly([q[0], q[1], q[2]], col, c, gloss: 1);
      } else {
        m.poly(q, col, c, gloss: 1);
      }
    }
  }
  // the number sits in a white disc, on the middle of the band, facing the viewer (the picture looks at the ball from the -z side)
  final disc = <V3>[for (var k = 0; k < 64; k++) V3(math.sin(.42) * math.cos(k * math.pi / 32), math.sin(.42) * math.sin(k * math.pi / 32), -math.cos(.42)) * 1.003];
  m.decal(disc, white, const V3(0, 0, -.5));
  m.decal([const V3(-.22, -.22, -1.008), const V3(.22, -.22, -1.008), const V3(.22, .22, -1.008), const V3(-.22, .22, -1.008)], white, const V3(0, 0, -.5), text: number, textColor: const Color(0xFF15161B));
  return m;
}

List<Item> _chess() {
  final slab = Mesh()..box(-2.95, 2.95, 0, .3, -2.95, 2.95, _woodDark, gloss: .6);
  final squares = Mesh();
  for (var r = 0; r < 6; r++) {
    for (var c = 0; c < 6; c++) {
      squares.box(-2.7 + c * .9, -1.8 + c * .9, .3, .36, -2.7 + r * .9, -1.8 + r * .9, (r + c).isEven ? const Color(0xFFF2DEB8) : const Color(0xFF9B5D3A), gloss: .5);
    }
  }
  const ivory = Color(0xFFF6EAD0), ebony = Color(0xFF2A2C34);
  Item pc(String k, Color c, int col, int row, double s) => Item(pieceMesh(k, c), tr: Tr(t: V3(-2.25 + col * .9, .36, -2.25 + row * .9), s: s), layer: 2);
  return [
    layerItem(slab, 0),
    layerItem(squares, 1),
    pc('king', ivory, 3, 4, .36),
    pc('queen', ivory, 1, 3, .34),
    pc('pawn', ivory, 3, 1, .34),
    pc('rook', ebony, 4, 2, .34),
    pc('pawn', ebony, 1, 1, .34),
  ];
}

List<Item> _cricket() {
  final field = Mesh();
  disc(field, 0, 0, 0, 2.7, .25, const Color(0xFF3E9B3C), top: const Color(0xFF58B94A), gloss: .2, sides: 40);
  final strip = Mesh()..box(-.7, .7, .25, .262, -2.2, 2.2, const Color(0xFFD9BE8A), gloss: .1);
  final items = <Item>[layerItem(field, 0), layerItem(strip, 1)];
  final stumps = Mesh();
  for (final x in const [-.3, 0.0, .3]) {
    stumps.tube(V3(x, .26, 0), V3(x, 2.2, 0), .06, .06, const Color(0xFFF1DEB4), sides: 8, caps: true, gloss: .6);
  }
  for (final x in const [-.15, .15]) {
    stumps.tube(V3(x - .14, 2.27, 0), V3(x + .14, 2.27, 0), .04, .04, const Color(0xFFD9A441), sides: 6, caps: true, gloss: .6);
  }
  items.add(Item(stumps, tr: const Tr(t: V3(.3, 0, 1.2))));
  items.add(Item(_bat(), tr: const Tr(t: V3(-.95, .26, -.5), roll: -.22, pitch: -.3, yaw: .2, s: .95)));
  items.add(Item(_cricketBall(), tr: const Tr(t: V3(1.1, .67, -1.2), roll: .5, yaw: .3)));
  return items;
}

Mesh _bat() {
  final bat = Mesh();
  bat.hexa([const V3(-.34, 0, -.1), const V3(.34, 0, -.1), const V3(.34, 0, .1), const V3(-.34, 0, .1)], [const V3(-.42, 2.6, -.15), const V3(.42, 2.6, -.15), const V3(.42, 2.6, .15), const V3(-.42, 2.6, .15)], const Color(0xFFE8C07A), gloss: .6);
  bat.box(-.3, .3, 1.6, 2.5, -.17, -.12, const Color(0xFFF3D79A), gloss: .5);
  bat.tube(const V3(0, 2.55, 0), const V3(0, 3.9, 0), .1, .1, const Color(0xFFE8C07A), sides: 10, gloss: .4);
  bat.tube(const V3(0, 3.1, 0), const V3(0, 3.95, 0), .13, .13, const Color(0xFF1F5FD0), sides: 10, caps: true, gloss: .5);
  return bat;
}

Mesh _cricketBall() {
  final ball = Mesh()..sphere(const V3(0, 0, 0), .42, const Color(0xFFC62828), seg: 20, rings: 12, gloss: .95);
  for (var i = 0; i < 22; i++) {
    final a = i * 2 * math.pi / 22;
    ball.sphere(V3(math.sin(a) * .0 + math.sin(a) * .1 * math.sin(i * 2.0), math.sin(a) * .41, math.cos(a) * .41), .04, const Color(0xFFF4E8CF), seg: 5, rings: 3, gloss: .2);
  }
  return ball;
}

List<Item> _penalty() {
  final field = Mesh();
  disc(field, 0, 0, 0, 3.0, .22, const Color(0xFF2F9A45), top: const Color(0xFF4DBB5B), gloss: .2, sides: 40);
  final line = Mesh()..box(-2.6, 2.6, .22, .232, 1.1, 1.18, const Color(0xFFF2F6F2), gloss: .1);
  final items = <Item>[layerItem(field, 0), layerItem(line, 1)];
  final goal = Mesh();
  const white = Color(0xFFF4F6F8);
  goal.tube(const V3(-2.2, .22, 1.3), const V3(-2.2, 2.4, 1.3), .1, .1, white, sides: 10, caps: true, gloss: .8);
  goal.tube(const V3(2.2, .22, 1.3), const V3(2.2, 2.4, 1.3), .1, .1, white, sides: 10, caps: true, gloss: .8);
  goal.tube(const V3(-2.2, 2.4, 1.3), const V3(2.2, 2.4, 1.3), .1, .1, white, sides: 10, caps: true, gloss: .8);
  for (final x in const [-2.2, 2.2]) {
    goal.tube(V3(x, 2.4, 1.3), V3(x, .22, 3.0), .05, .05, white, sides: 6, caps: true, gloss: .6);
    goal.tube(V3(x, .22, 1.3), V3(x, .22, 3.0), .05, .05, white, sides: 6, caps: true, gloss: .6);
  }
  const net = Color(0xFFDDE4EA);
  for (var i = 0; i <= 11; i++) {
    final x = -2.2 + i * .4;
    goal.tube(V3(x, .22, 3.0), V3(x, 1.95, 3.0), .016, .016, net, sides: 4, gloss: .1);
    goal.tube(V3(x, 2.4, 1.3), V3(x, 1.95, 3.0), .013, .013, net, sides: 4, gloss: .1);
  }
  for (var j = 0; j <= 6; j++) {
    goal.tube(V3(-2.2, .22 + j * .29, 3.0), V3(2.2, .22 + j * .29, 3.0), .016, .016, net, sides: 4, gloss: .1);
  }
  items.add(Item(goal, atomic: false));
  items.add(Item(ballMesh(.62), tr: const Tr(t: V3(.3, .84, -1.0), yaw: .5, roll: .2)));
  return items;
}

List<Item> _billiard() {
  final body = Mesh()..box(-3.2, 3.2, .3, 1.0, -2.0, 2.0, const Color(0xFF1B8A55), gloss: .25);
  final rails = Mesh();
  rails.box(-3.5, 3.5, .1, 1.1, -2.3, -1.95, _wood, gloss: .7);
  rails.box(-3.5, 3.5, .1, 1.1, 1.95, 2.3, _wood, gloss: .7);
  rails.box(-3.5, -3.15, .1, 1.1, -2.3, 2.3, _wood, gloss: .7);
  rails.box(3.15, 3.5, .1, 1.1, -2.3, 2.3, _wood, gloss: .7);
  for (final x in const [-2.8, 2.6]) {
    for (final z in const [-1.7, 1.5]) {
      rails.box(x, x + .2, 0, .3, z, z + .2, _woodDark, gloss: .5);
    }
  }
  final cushions = Mesh();
  cushions.box(-3.15, 3.15, 1.0, 1.12, -1.95, -1.82, const Color(0xFF136E43), gloss: .3);
  cushions.box(-3.15, 3.15, 1.0, 1.12, 1.82, 1.95, const Color(0xFF136E43), gloss: .3);
  final pockets = Mesh();
  for (final p in const [(-3.05, -1.85), (3.05, -1.85), (-3.05, 1.85), (3.05, 1.85), (0.0, -1.9), (0.0, 1.9)]) {
    disc(pockets, p.$1, 1.0, p.$2, .26, .014, const Color(0xFF0A0A0C), gloss: .1);
  }
  final items = <Item>[layerItem(body, 0), layerItem(rails, 1), layerItem(cushions, 2), layerItem(pockets, 3)];
  const cols = [Color(0xFFF2C500), Color(0xFF1F5FD0), Color(0xFFD93025), Color(0xFF7B2FBE), Color(0xFFFF7A00), Color(0xFF16783B), Color(0xFF151515), Color(0xFF7A1F2B), Color(0xFFF2C500)];
  var n = 0;
  for (var row = 0; row < 3; row++) {
    for (var k = 0; k <= row; k++) {
      final x = 1.2 + row * .5, z = (k - row / 2) * .56;
      final m = Mesh()..sphere(const V3(0, 0, 0), .28, cols[n % cols.length], seg: 16, rings: 10, gloss: .95);
      m.sphere(const V3(0, .02, -.13), .16, const Color(0xFFF7F3EA), seg: 8, rings: 5, gloss: .8);
      items.add(Item(m, tr: Tr(t: V3(x, 1.28, z), yaw: .8 * n), layer: 4));
      n++;
    }
  }
  items.add(Item(Mesh()..sphere(const V3(0, 0, 0), .28, const Color(0xFFF7F3EA), seg: 16, rings: 10, gloss: .95), tr: const Tr(t: V3(-1.2, 1.28, .3)), layer: 4));
  final cue = Mesh();
  cue.tube(const V3(0, 0, 0), const V3(0, 0, 5.2), .07, .14, const Color(0xFFE8C98A), sides: 10, caps: true, gloss: .7);
  cue.tube(const V3(0, 0, 0), const V3(0, 0, .2), .07, .07, const Color(0xFF3A7BD5), sides: 10, caps: true, gloss: .3);
  items.add(Item(cue, tr: const Tr(t: V3(-2.4, 1.45, -.5), yaw: .1, pitch: .03), layer: 4));
  return items;
}

List<Item> _moto() {
  final road = Mesh()..box(-2.6, 2.6, 0, .2, -3.0, 3.0, const Color(0xFF383B44), gloss: .2);
  final lines = Mesh();
  lines.box(-2.6, -2.4, .2, .23, -3.0, 3.0, const Color(0xFFE9B72A), gloss: .1);
  lines.box(2.4, 2.6, .2, .23, -3.0, 3.0, const Color(0xFFF2F2F2), gloss: .1);
  for (var i = -2; i <= 2; i++) {
    lines.box(-.07, .07, .2, .23, i * 1.3 - .4, i * 1.3 + .4, const Color(0xFFF2F2F2), gloss: .1);
  }
  return [
    layerItem(road, 0),
    layerItem(lines, 1),
    Item(bikeMesh(), tr: const Tr(t: V3(0, .2, -.2), yaw: .28, s: 2.1)),
  ];
}

List<Item> _cards() {
  const ink = Color(0xFFD62B2B), dark = Color(0xFF1C1F27);
  return [
    Item(cardMesh(rank: '8', suit: 'S', ink: dark), tr: const Tr(roll: .52, pitch: -.16, t: V3(-1.0, 0, .12), s: 1.3)),
    Item(cardMesh(rank: '8', suit: 'D', ink: ink), tr: const Tr(roll: .02, pitch: -.16, t: V3(0, 0, 0), s: 1.3)),
    Item(cardMesh(rank: '8', suit: 'H', ink: ink), tr: const Tr(roll: -.52, pitch: -.16, t: V3(1.0, 0, .12), s: 1.3)),
  ];
}

List<Item> _marriage() {
  const ink = Color(0xFFD62B2B);
  final badge = Mesh();
  badge.tube(const V3(0, 0, 0), const V3(0, 0, .14), .62, .62, const Color(0xFFE5A100), sides: 32, caps: true, gloss: .95, capColor: const Color(0xFFFFD34D));
  badge.tube(const V3(0, 0, -.001), const V3(0, 0, -.02), .5, .5, const Color(0xFFFFE680), sides: 32, caps: true, gloss: .9);
  badge.decal([const V3(-.48, -.3, -.03), const V3(.48, -.3, -.03), const V3(.48, .3, -.03), const V3(-.48, .3, -.03)], const Color(0xFF3B2A00), const V3(0, 0, 1), text: '29', textColor: const Color(0xFF3B2A00));
  return [
    Item(cardMesh(rank: 'Q', suit: 'H', ink: ink), tr: const Tr(roll: -.42, pitch: -.16, t: V3(.7, 0, .1), s: 1.3)),
    Item(cardMesh(rank: 'K', suit: 'H', ink: ink), tr: const Tr(roll: .24, pitch: -.16, t: V3(-.5, 0, 0), s: 1.3)),
    Item(badge, tr: const Tr(t: V3(1.5, .5, -.5), pitch: -.12), layer: 2),
  ];
}

List<Item> _archery() {
  final ground = Mesh();
  disc(ground, 0, 0, 0, 2.8, .22, const Color(0xFF4A9B3E), top: const Color(0xFF63B552), gloss: .2, sides: 40);
  final items = <Item>[layerItem(ground, 0)];
  final stand = Mesh();
  stand.tube(const V3(-1.0, .22, 1.0), const V3(-.2, 2.6, .15), .08, .08, _woodDark, sides: 8, caps: true, gloss: .4);
  stand.tube(const V3(1.0, .22, 1.0), const V3(.2, 2.6, .15), .08, .08, _woodDark, sides: 8, caps: true, gloss: .4);
  stand.tube(const V3(0, .22, -.9), const V3(0, 2.5, .1), .08, .08, _woodDark, sides: 8, caps: true, gloss: .4);
  items.add(Item(stand, atomic: false, layer: 1));
  final target = _archeryTarget();
  items.add(Item(target, tr: const Tr(t: V3(0, 2.6, 0), pitch: -.18), layer: 2));
  items.add(Item(_arrow(), tr: const Tr(t: V3(.12, 2.75, -.28), pitch: -.18, yaw: .04, s: 1.05), layer: 3));
  items.add(Item(_arrow(), tr: const Tr(t: V3(-.8, 3.1, -.3), pitch: -.18, yaw: -.06, s: 1.05), layer: 3));
  return items;
}

Mesh _archeryTarget() {
  final target = Mesh();
  const rings = [(1.9, Color(0xFFF7F3EA)), (1.55, Color(0xFF1E2230)), (1.2, Color(0xFF2E72DE)), (.85, Color(0xFFD93025)), (.5, Color(0xFFFFC21A))];
  var z = 0.0;
  for (final r in rings) {
    discZ(target, 0, 0, z, r.$1, .22 - z * .6, r.$2, gloss: .7, sides: 36);
    z -= .03;
  }
  return target;
}

Mesh _arrow() {
  {
    final a = Mesh();
    a.tube(const V3(0, 0, 0), const V3(0, 0, 2.2), .06, .06, const Color(0xFFE8C98A), sides: 6, caps: true, gloss: .5);
    a.tube(const V3(0, 0, -.14), const V3(0, 0, .02), .0, .09, const Color(0xFF9AA1AB), sides: 6, caps: true, gloss: .9);
    for (final ang in const [0.0, 2.1, 4.2]) {
      final c = math.cos(ang), sn = math.sin(ang);
      a.hexa([V3(c * .05, sn * .05, 1.7), V3(c * .05, sn * .05, 2.25), V3(c * .05 + .002, sn * .05, 2.25), V3(c * .05 + .002, sn * .05, 1.7)],
          [V3(c * .34, sn * .34, 1.75), V3(c * .34, sn * .34, 2.4), V3(c * .34 + .002, sn * .34, 2.4), V3(c * .34 + .002, sn * .34, 1.75)], const Color(0xFFD93025), gloss: .3);
    }
    return a;
  }
}

List<Item> _bounce() {
  final items = <Item>[];
  Mesh pad(Color c) {
    final m = Mesh();
    disc(m, 0, 0, 0, 1.2, .34, darken(c, .15), top: lighten(c, .15), gloss: .8, sides: 32);
    disc(m, 0, .34, 0, .92, .02, lighten(c, .45), gloss: .6, sides: 32);
    return m;
  }

  items.add(Item(pad(const Color(0xFF2FD07A)), tr: const Tr(t: V3(-.9, 0, 1.5))));
  items.add(Item(pad(const Color(0xFF27B8E8)), tr: const Tr(t: V3(1.5, 1.0, .4))));
  items.add(Item(pad(const Color(0xFFFFC21A)), tr: const Tr(t: V3(-.3, 2.0, -.9))));
  final ball = Mesh()..sphere(const V3(0, 0, 0), .95, const Color(0xFFE5334F), seg: 44, rings: 28, gloss: 1);
  ball.sphere(const V3(-.34, .36, -.66), .26, const Color(0xFFFFB3C0), seg: 10, rings: 6, gloss: .9);
  items.add(Item(ball, tr: const Tr(t: V3(-.3, 3.6, -.9))));
  return items;
}

List<Item> _pad() {
  const body = Color(0xFFE9EDF7), edge = Color(0xFFC7CEE0);
  final m = Mesh();
  m.hexa([const V3(-1.5, 0, -.75), const V3(1.5, 0, -.75), const V3(1.5, 0, .85), const V3(-1.5, 0, .85)], [const V3(-1.4, .65, -.7), const V3(1.4, .65, -.7), const V3(1.4, .65, .8), const V3(-1.4, .65, .8)], body, gloss: .9);
  for (final sx in const [-1.0, 1.0]) {
    disc(m, sx * 1.55, 0, .0, .85, .65, edge, top: body, gloss: .9, sides: 24);
    disc(m, sx * 1.75, 0, -.85, .7, .65, edge, top: body, gloss: .9, sides: 24);
  }
  const dc = Color(0xFF1B2030);
  m.box(-2.1, -1.25, .65, .77, -.1, .12, dc, gloss: .6);
  m.box(-1.77, -1.58, .65, .77, -.45, .47, dc, gloss: .6);
  const bc = [Color(0xFF34D07A), Color(0xFFE5334F), Color(0xFF2E72DE), Color(0xFFFFC21A)];
  const bp = [(1.9, .42), (2.2, -.05), (1.6, -.05), (1.9, -.5)];
  for (var i = 0; i < 4; i++) {
    disc(m, bp[i].$1, .65, bp[i].$2, .2, .12, darken(bc[i], .1), top: lighten(bc[i], .2), gloss: .9, sides: 16);
  }
  for (final p in const [(-.85, -.48), (.85, -.48)]) {
    disc(m, p.$1, .65, p.$2, .26, .12, dc, gloss: .6, sides: 16);
    disc(m, p.$1, .77, p.$2, .18, .08, const Color(0xFF3A4156), gloss: .8, sides: 16);
  }
  m.box(-.3, .3, .65, .72, .1, .45, const Color(0xFF3A7BD5), gloss: .8);
  return [Item(m, tr: const Tr(yaw: -.25, s: .9), atomic: false)];
}

// =====================================================================================================================
// Cache: each picture is drawn once into an image
// =====================================================================================================================
class Illustrations {
  Illustrations._();
  static final Map<String, ui.Image> _done = {};
  static final List<String> _queue = [];
  static final Set<String> _known = {};
  static bool _busy = false;
  static final ValueNotifier<int> changed = ValueNotifier(0);

  static const _view = {
    'carrom': (.35, .8),
    'chess': (.45, .62),
    'cricket': (.5, .5),
    'penalty': (.3, .42),
    'billiard': (.35, .6),
    'moto': (-.7, .38),
    'cards': (0.0, .18),
    'marriage29': (0.0, .18),
    'archery': (.45, .22),
    'bounce': (.3, .3),
    'i_chess': (.25, .2),
    'i_carrom': (.35, .45),
    'i_cricket': (.4, .35),
    'i_penalty': (.2, .3),
    'i_billiard': (0.0, .12),
    'i_moto': (-.7, .3),
    'i_archery': (.2, .12),
    'i_cards': (0.0, .18),
    'i_marriage29': (0.0, .18),
    'i_bounce': (.3, .3),
    'cat_favorites': (0.0, .1),
    'cat_board': (.25, .2),
    'cat_sports': (.2, .3),
    'cat_arcade': (0.1, .9),
  };

  /// The finished picture, or null while it is still being drawn (one picture per frame, so the lobby never stalls).
  static ui.Image? image(String id) {
    final im = _done[id];
    if (im == null && _known.add(id)) {
      _queue.add(id);
      _next();
    }
    return im;
  }

  /// Draws picture [id] right now at [px] x [px] pixels (the app icon uses this at high resolution).
  static Future<ui.Image> renderAt(String id, double px, {double? shadow}) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, px, px));
    if (id == 'cat_popular') {
      _flame(c, px);
    } else {
      final v = _view[id] ?? (.4, .5);
      paintIllustration(c, px, _scene(id), az: v.$1, el: v.$2, shadow: shadow ?? (id.startsWith('cat_') ? 0 : .5));
    }
    return rec.endRecording().toImage(px.toInt(), px.toInt());
  }

  static void _next() {
    if (_busy || _queue.isEmpty) return;
    _busy = true;
    final id = _queue.removeAt(0);
    final binding = SchedulerBinding.instance;
    binding.addPostFrameCallback((_) async {
      try {
        _done[id] = await renderAt(id, 400);
        changed.value++;
      } catch (e) {
        debugPrint('illustration $id failed: $e');
      }
      _busy = false;
      _next();
    });
    binding.scheduleFrame();
  }

  static void _flame(Canvas c, double s) {
    Path drop(double w, double h, double cx, double by) => Path()
      ..moveTo(cx, by - h)
      ..cubicTo(cx + w * .15, by - h * .72, cx + w * .62, by - h * .55, cx + w * .55, by - h * .22)
      ..cubicTo(cx + w * .5, by + h * .02, cx + w * .2, by + h * .06, cx, by + h * .06)
      ..cubicTo(cx - w * .2, by + h * .06, cx - w * .55, by + h * .02, cx - w * .55, by - h * .22)
      ..cubicTo(cx - w * .6, by - h * .45, cx - w * .2, by - h * .5, cx - w * .1, by - h * .78)
      ..cubicTo(cx - w * .05, by - h * .9, cx - w * .02, by - h * .95, cx, by - h)
      ..close();
    final outer = drop(s * .8, s * .86, s * .5, s * .9);
    c.drawPath(outer.shift(Offset(0, s * .025)), Paint()..color = const Color(0x55000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .03));
    c.drawPath(outer, Paint()..shader = ui.Gradient.linear(Offset(s * .5, s * .04), Offset(s * .5, s * .95), const [Color(0xFFFFD34D), Color(0xFFFF8A1F), Color(0xFFE5361B)], const [0, .5, 1]));
    final mid = drop(s * .55, s * .6, s * .5, s * .92);
    c.drawPath(mid, Paint()..shader = ui.Gradient.linear(Offset(s * .5, s * .3), Offset(s * .5, s * .93), const [Color(0xFFFFF2A8), Color(0xFFFFB02E)]));
    final core = drop(s * .26, s * .3, s * .5, s * .92);
    c.drawPath(core, Paint()..color = const Color(0xFFFFFBE0));
    c.drawPath(
      Path()
        ..moveTo(s * .3, s * .5)
        ..quadraticBezierTo(s * .27, s * .66, s * .34, s * .76)
        ..quadraticBezierTo(s * .31, s * .62, s * .38, s * .48)
        ..close(),
      Paint()..color = const Color(0x88FFFFFF),
    );
  }
}

/// Shows the illustration [id] once it is drawn, [fallback] until then.
class IllustrationView extends StatelessWidget {
  const IllustrationView(this.id, {super.key, required this.fallback, this.fit = BoxFit.contain});
  final String id;
  final Widget fallback;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: Illustrations.changed,
        builder: (_, _, _) {
          final im = Illustrations.image(id);
          return im == null ? fallback : RawImage(image: im, fit: fit, filterQuality: FilterQuality.medium);
        },
      );
}
