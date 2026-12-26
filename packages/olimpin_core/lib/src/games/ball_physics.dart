import 'dart:math' as math;
import 'dart:ui';

/// A round piece on a flat table (a carrom coin, a billiard ball). Units are the table's own units.
class Ball {
  Ball({required this.p, required this.r, this.m = 1, this.kind = 0, this.tag = ''}) : v = Offset.zero;
  Offset p;
  Offset v;
  final double r;
  final double m;

  /// Game specific (colour / team).
  int kind;
  final String tag;
  bool pocketed = false;
  bool get moving => v.distanceSquared > 0.4;
}

/// A rectangle with pockets: walls bounce, a ball whose centre reaches a pocket drops in.
class BallTable {
  BallTable({required this.bounds, required this.pockets, required this.pocketR, this.friction = .42, this.wall = .78, this.hit = .94});
  final Rect bounds;
  final List<Offset> pockets;
  final double pocketR;

  /// Fraction of speed left after one second of sliding.
  final double friction;
  final double wall;
  final double hit;

  bool anyMoving(Iterable<Ball> balls) => balls.any((b) => !b.pocketed && b.moving);

  /// Moves everything by [dt] seconds. Returns the balls that dropped into a pocket during the step and counts contacts in [onHit].
  List<Ball> step(List<Ball> balls, double dt, {void Function(double speed)? onHit}) {
    final dropped = <Ball>[];
    var fastest = 0.0;
    for (final b in balls) {
      if (!b.pocketed) fastest = math.max(fastest, b.v.distance);
    }
    final n = math.max(1, math.min(12, (fastest * dt / 2.2).ceil()));
    final h = dt / n;
    final damp = math.pow(friction, h).toDouble();
    for (var s = 0; s < n; s++) {
      for (final b in balls) {
        if (b.pocketed) continue;
        b.p += b.v * h;
        b.v = b.v * damp;
        if (b.v.distanceSquared < 0.4) b.v = Offset.zero;
        // walls
        final l = bounds.left + b.r, r = bounds.right - b.r, t = bounds.top + b.r, bt = bounds.bottom - b.r;
        if (b.p.dx < l) {
          b.p = Offset(l, b.p.dy);
          if (b.v.dx < 0) b.v = Offset(-b.v.dx * wall, b.v.dy);
        } else if (b.p.dx > r) {
          b.p = Offset(r, b.p.dy);
          if (b.v.dx > 0) b.v = Offset(-b.v.dx * wall, b.v.dy);
        }
        if (b.p.dy < t) {
          b.p = Offset(b.p.dx, t);
          if (b.v.dy < 0) b.v = Offset(b.v.dx, -b.v.dy * wall);
        } else if (b.p.dy > bt) {
          b.p = Offset(b.p.dx, bt);
          if (b.v.dy > 0) b.v = Offset(b.v.dx, -b.v.dy * wall);
        }
        for (final k in pockets) {
          if ((b.p - k).distance < pocketR) {
            b.pocketed = true;
            b.v = Offset.zero;
            dropped.add(b);
            break;
          }
        }
      }
      for (var i = 0; i < balls.length; i++) {
        final a = balls[i];
        if (a.pocketed) continue;
        for (var j = i + 1; j < balls.length; j++) {
          final c = balls[j];
          if (c.pocketed) continue;
          final d = c.p - a.p;
          final dist = d.distance;
          final min = a.r + c.r;
          if (dist >= min || dist == 0) continue;
          final nrm = d / dist;
          final overlap = min - dist;
          final tm = a.m + c.m;
          a.p -= nrm * (overlap * c.m / tm);
          c.p += nrm * (overlap * a.m / tm);
          final rv = (c.v - a.v);
          final vn = rv.dx * nrm.dx + rv.dy * nrm.dy;
          if (vn < 0) {
            final jImp = -(1 + hit) * vn / (1 / a.m + 1 / c.m);
            a.v -= nrm * (jImp / a.m);
            c.v += nrm * (jImp / c.m);
            onHit?.call(-vn);
          }
        }
      }
    }
    return dropped;
  }
}

/// Is the straight path of a ball of radius [r] from [from] to [to] free of the [others]?
bool pathClear(Offset from, Offset to, double r, Iterable<Ball> others) {
  final d = to - from;
  final len2 = d.distanceSquared;
  for (final o in others) {
    if (o.pocketed) continue;
    double t = len2 == 0 ? 0 : ((o.p - from).dx * d.dx + (o.p - from).dy * d.dy) / len2;
    if (t < 0 || t > 1) continue;
    final closest = from + d * t;
    if ((o.p - closest).distance < o.r + r - 0.01) return false;
  }
  return true;
}
