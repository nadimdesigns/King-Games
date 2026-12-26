import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';

import 'chess_engine.dart';

const _fw = .55; // frame width, in squares
const _slab = .34; // board thickness
const _lightSq = Color(0xFFF0D9B0);
const _darkSq = Color(0xFFB07A4C);

/// The camera used for the chess board. Public so tests can work out where a square is on screen.
Cam3 chessCamFor(Size size) => Cam3.fit(
      w: 8,
      h: 8,
      size: size,
      fit: const [
        (-_fw, -_fw, 0),
        (8 + _fw, -_fw, 0),
        (-_fw, 8 + _fw, -_slab),
        (8 + _fw, 8 + _fw, -_slab),
        (.5, .5, 1.85), // top of a king on the far rank
        (7.5, .5, 1.85),
      ],
      pitch: .92,
      distance: 2.6,
      pad: const EdgeInsets.fromLTRB(6, 4, 6, 10),
    );

/// The square (0..63) under a touch at [px]. Tall pieces appear above their square, so we also try a point half way up a piece.
int? chessSquareAt(Cam3 cam, Offset px, ChessPos pos, {int? selected, List<ChessMove> targets = const []}) {
  int? sqAt(Offset g) {
    final f = g.dx.floor(), row = g.dy.floor();
    if (f < 0 || f > 7 || row < 0 || row > 7) return null;
    return (7 - row) * 8 + f;
  }

  final low = sqAt(cam.unproject(px));
  final high = sqAt(cam.unproject(px, .45));
  if (selected != null) {
    if (low != null && targets.any((m) => m.to == low)) return low;
    if (high != null && targets.any((m) => m.to == high)) return high;
  }
  if (low != null && pos.board[low] > 0) return low;
  if (high != null && pos.board[high] > 0) return high;
  if (low != null && pos.board[low] != 0) return low;
  if (high != null && pos.board[high] != 0) return high;
  return low;
}

class Chess3DPainter extends CustomPainter {
  Chess3DPainter(this.cam, this.pos, this.selected, this.targets, this.last);
  final Cam3 cam;
  final ChessPos pos;
  final int? selected;
  final List<ChessMove> targets;
  final ChessMove? last;

  @override
  void paint(Canvas canvas, Size size) {
    _boardBody(canvas);
    final checkSq = pos.inCheck(pos.whiteToMove) ? pos.kingSquare(pos.whiteToMove) : -1;
    for (var sq = 0; sq < 64; sq++) {
      final f = sq % 8, row = 7 - sq ~/ 8;
      final light = (f + sq ~/ 8) % 2 == 1;
      final path = cam.quad(f.toDouble(), row.toDouble(), f + 1.0, row + 1.0);
      canvas.drawPath(path, Paint()..color = light ? _lightSq : _darkSq);
      if (last != null && (sq == last!.from || sq == last!.to)) canvas.drawPath(path, Paint()..color = const Color(0x77FFE066));
      if (sq == selected) canvas.drawPath(path, Paint()..color = const Color(0x99FFD000));
      if (sq == checkSq) {
        final e = cam.ellipse(f + .5, row + .5, .62);
        canvas.drawOval(e, Paint()..shader = const RadialGradient(colors: [Color(0xDDFF2D1F), Color(0x00FF2D1F)]).createShader(e));
      }
    }
    // wood sheen over all the squares
    final bounds = cam.quad(0, 0, 8, 8);
    canvas.drawPath(bounds, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0x22FFFFFF), Color(0x00FFFFFF), Color(0x22000000)]).createShader(bounds.getBounds()));
    canvas.drawPath(bounds, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF3A2312));
    _labels(canvas);
    // shadows first, so they never fall over a neighbouring piece
    for (var sq = 0; sq < 64; sq++) {
      if (pos.board[sq] == 0) continue;
      softShadow(canvas, cam, sq % 8 + .5, 7 - sq ~/ 8 + .5, .34, alpha: .42, shift: const Offset(.5, .35));
    }
    // pieces, far rank first
    for (var row = 0; row < 8; row++) {
      for (var f = 0; f < 8; f++) {
        final sq = (7 - row) * 8 + f;
        final p = pos.board[sq];
        if (p == 0) continue;
        _piece(canvas, f + .5, row + .5, p, sq == selected ? .13 : 0);
      }
    }
    for (final m in targets) {
      if (m.promo != 0 && m.promo != queen) continue;
      final gx = m.to % 8 + .5, gy = 7 - m.to ~/ 8 + .5;
      if (pos.board[m.to] != 0 || m.ep) {
        final e = cam.ellipse(gx, gy, .46);
        canvas.drawOval(e, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2, e.width * .07)
          ..color = const Color(0xCCE53935));
      } else {
        final e = cam.ellipse(gx, gy, .15);
        canvas.drawOval(e, Paint()..shader = const RadialGradient(colors: [Color(0xEE7CFF8A), Color(0xAA1B8E2A)]).createShader(e));
      }
    }
  }

  void _boardBody(Canvas canvas) {
    // soft shadow on the table under the board
    boardShadow(canvas, cam, -_fw, -_fw, 8 + _fw, 8 + _fw, spread: .7);
    cam.box(canvas, -_fw, -_fw, 8 + _fw, 8 + _fw, -_slab, 0, top: const Color(0xFF5B3418), side: const Color(0xFF3E2410), sideDark: const Color(0xFF2E1A0B));
    // bevel on the frame
    canvas.drawPath(cam.quad(-_fw + .07, -_fw + .07, 8 + _fw - .07, 8 + _fw - .07), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x55FFD9A0));
  }

  void _labels(Canvas canvas) {
    for (var i = 0; i < 8; i++) {
      _text(canvas, 'abcdefgh'[i], cam.project(i + .5, 8 + _fw / 2), cam.unit(i + .5, 8.2) * .3);
      _text(canvas, '${i + 1}', cam.project(-_fw / 2, 7 - i + .5), cam.unit(-.3, 7 - i + .5) * .3);
    }
  }

  void _text(Canvas canvas, String t, Offset at, double size) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: const Color(0xFFE9CFA0), fontSize: size, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  // ------------------------------------------------------------------ pieces

  void _piece(Canvas canvas, double gx, double gy, int piece, double lift) {
    final white = piece > 0;
    final shade = white
        ? const [Color(0xFFB9AC92), Color(0xFFFFFFFF), Color(0xFFEDE4D0), Color(0xFF8E8068)]
        : const [Color(0xFF2E211D), Color(0xFF7A645B), Color(0xFF2B1D19), Color(0xFF0A0605)];
    final cap = white ? const Color(0xFFFFFCF2) : const Color(0xFF5A4640);
    final crease = white ? const Color(0x553A2A1A) : const Color(0x66000000);
    switch (piece.abs()) {
      case pawn:
        _lathe(canvas, gx, gy, lift, _pawn, 1.2, shade, cap, crease, creases: const [3, 7]);
      case rook:
        _lathe(canvas, gx, gy, lift, _rook, 1.35, shade, cap, crease, creases: const [3, 5], hollowTop: true);
      case knight:
        _lathe(canvas, gx, gy, lift, _knightBase, 1.0, shade, cap, crease, creases: const [3]);
        _knight(canvas, gx, gy, lift, white, shade);
      case bishop:
        _lathe(canvas, gx, gy, lift, _bishop, 1.4, shade, cap, crease, creases: const [3, 6]);
        _bishopSlit(canvas, gx, gy, lift, white);
      case queen:
        _lathe(canvas, gx, gy, lift, _queen, 1.6, shade, cap, crease, creases: const [3, 6, 11], crown: .88 * 1.6);
      case king:
        _lathe(canvas, gx, gy, lift, _king, 1.5, shade, cap, crease, creases: const [3, 6, 11]);
        _cross(canvas, gx, gy, lift, shade);
    }
  }

  /// A turned (lathe) solid: stacked rings seen in perspective, shaded left to right.
  void _lathe(Canvas canvas, double gx, double gy, double lift, List<(double, double)> prof, double hs, List<Color> shade, Color cap, Color crease, {List<int> creases = const [], bool hollowTop = false, double? crown}) {
    final rings = <(Offset, Rect)>[];
    for (final (r, h) in prof) {
      final e = cam.ellipse(gx, gy, math.max(r, .0001), h * hs + lift);
      rings.add((e.center, e));
    }
    final body = Path();
    for (var i = 0; i < rings.length - 1; i++) {
      final a = rings[i].$2, b = rings[i + 1].$2;
      body
        ..moveTo(a.right, a.center.dy)
        ..arcTo(a, 0, math.pi, false)
        ..lineTo(b.left, b.center.dy)
        ..arcTo(b, math.pi, -math.pi, false)
        ..close();
    }
    final maxR = rings.map((r) => r.$2.width / 2).reduce(math.max);
    final cx = rings.first.$1.dx;
    final shader = LinearGradient(colors: shade, stops: const [0, .3, .62, 1]).createShader(Rect.fromLTRB(cx - maxR, 0, cx + maxR, 1));
    canvas.drawPath(body, Paint()..shader = shader);
    // light from above: surfaces facing up are brighter, undersides of collars and flares darker
    for (var i = 0; i < rings.length - 1; i++) {
      final dh = prof[i + 1].$2 - prof[i].$2;
      if (dh <= 0) continue;
      final slope = (prof[i + 1].$1 - prof[i].$1) / dh;
      final a = rings[i].$2, b = rings[i + 1].$2;
      final seg = Path()
        ..moveTo(a.right, a.center.dy)
        ..arcTo(a, 0, math.pi, false)
        ..lineTo(b.left, b.center.dy)
        ..arcTo(b, math.pi, -math.pi, false)
        ..close();
      if (slope > 0) {
        canvas.drawPath(seg, Paint()..color = Color.fromRGBO(0, 0, 0, (slope * .45).clamp(0, .5)));
      } else {
        canvas.drawPath(seg, Paint()..color = Color.fromRGBO(255, 255, 255, (-slope * .3).clamp(0, .28)));
      }
    }
    // outline of the silhouette
    final outline = Path()..moveTo(rings.first.$2.right, rings.first.$2.center.dy);
    for (var i = 1; i < rings.length; i++) {
      outline.lineTo(rings[i].$2.right, rings[i].$2.center.dy);
    }
    outline.lineTo(rings.last.$2.left, rings.last.$2.center.dy);
    for (var i = rings.length - 2; i >= 0; i--) {
      outline.lineTo(rings[i].$2.left, rings[i].$2.center.dy);
    }
    outline.arcTo(rings.first.$2, math.pi, -math.pi, false);
    canvas.drawPath(outline, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeJoin = StrokeJoin.round
      ..color = crease.withValues(alpha: .85));
    for (final i in creases) {
      if (i >= rings.length) continue;
      final e = rings[i].$2;
      canvas.drawArc(e, .15, math.pi - .3, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(.8, e.width * .03)
        ..color = crease);
    }
    final top = rings.last.$2;
    if (top.width > 1) {
      canvas.drawOval(top, Paint()
        ..shader = RadialGradient(center: const Alignment(-.3, -.3), colors: [lighten(cap, .2), cap, darken(cap, .2)]).createShader(top));
      if (hollowTop) {
        final inner = Rect.fromCenter(center: top.center.translate(0, top.height * .06), width: top.width * .6, height: top.height * .6);
        canvas.drawOval(inner, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [darken(shade[2], .55), shade[2]]).createShader(inner));
        // crenellation notches on the front rim
        for (final a in const [.55, 1.0, 1.5, 2.0, 2.6]) {
          final p = Offset(top.center.dx + math.cos(a) * top.width * .5, top.center.dy + math.sin(a) * top.height * .5);
          canvas.drawCircle(p, top.width * .055, Paint()..color = darken(shade[2], .5));
        }
      }
    }
    if (crown != null) {
      // little pearls around the crown rim and one on top
      final top2 = cam.ellipse(gx, gy, .25, crown + lift);
      for (var i = 0; i < 9; i++) {
        final a = i / 9 * math.pi * 2;
        final c = Offset(top2.center.dx + math.cos(a) * top2.width * .5, top2.center.dy + math.sin(a) * top2.height * .5);
        paintSphere(canvas, c.translate(0, -top2.width * .04), top2.width * .06, shade[2]);
      }
      paintSphere(canvas, cam.project(gx, gy, crown + .1 + lift), top2.width * .11, shade[2]);
    }
    // gloss: a thin vertical highlight on the left of the body
    final hl = Paint()
      ..color = const Color(0x22FFFFFF)
      ..strokeWidth = math.max(1, maxR * .12)
      ..strokeCap = StrokeCap.round;
    final p0 = cam.project(gx - .13, gy, prof[3].$2 * hs + lift), p1 = cam.project(gx - .08, gy, prof[math.min(prof.length - 2, 8)].$2 * hs + lift);
    canvas.drawLine(p0, p1, hl);
  }

  void _bishopSlit(Canvas canvas, double gx, double gy, double lift, bool white) {
    final a = cam.project(gx - .13, gy + .17, .66 * 1.4 + lift), b = cam.project(gx + .12, gy + .17, .8 * 1.4 + lift);
    canvas.drawLine(a, b, Paint()
      ..strokeWidth = cam.unit(gx, gy, .7) * .035
      ..strokeCap = StrokeCap.round
      ..color = white ? const Color(0xAA3A2A1A) : const Color(0xAA000000));
  }

  void _cross(Canvas canvas, double gx, double gy, double lift, List<Color> shade) {
    final u = cam.unit(gx, gy, 1.4);
    final base = cam.project(gx, gy, 1.34 + lift), top = cam.project(gx, gy, 1.74 + lift);
    final mid = cam.project(gx, gy, 1.6 + lift);
    final w = u * .075;
    final paint = Paint()..shader = LinearGradient(colors: shade, stops: const [0, .3, .62, 1]).createShader(Rect.fromLTRB(mid.dx - u * .12, 0, mid.dx + u * .12, 1));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(base.dx - w / 2, top.dy, base.dx + w / 2, base.dy), Radius.circular(w * .3)), paint);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(mid.dx - u * .12, mid.dy - w / 2, mid.dx + u * .12, mid.dy + w / 2), Radius.circular(w * .3)), paint);
  }

  void _knight(Canvas canvas, double gx, double gy, double lift, bool white, List<Color> shade) {
    final y0 = cam.project(gx, gy, .12 + lift).dy, y1 = cam.project(gx, gy, 1.2 + lift).dy;
    final ky = (y1 - y0) / (.1 - .76);
    final kx = cam.unit(gx, gy, .5) * 1.0 * (white ? 1 : -1);
    final anchor = cam.project(gx, gy, .12 + lift);
    Path place(double dx) => _knightPath.transform(Float64List.fromList([kx, 0, 0, 0, 0, ky, 0, 0, 0, 0, 1, 0, anchor.dx - .5 * kx + dx, anchor.dy - .76 * ky, 0, 1]));
    final main = place(0);
    final bounds = main.getBounds();
    // thickness: darker copies slid sideways behind the face
    for (var i = 4; i >= 1; i--) {
      canvas.drawPath(place(i * kx.abs() * .012 * (white ? 1 : -1) * -1), Paint()..color = darken(shade[2], .35));
    }
    canvas.drawPath(main, Paint()..shader = LinearGradient(colors: shade, stops: const [0, .3, .62, 1]).createShader(bounds));
    canvas.drawPath(main, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = white ? const Color(0x553A2A1A) : const Color(0x66000000));
    // eye and mane
    final eye = Offset(anchor.dx + (.53 - .5) * kx, anchor.dy + (.3 - .76) * ky);
    canvas.drawCircle(eye, math.max(1.1, kx.abs() * .028), Paint()..color = white ? const Color(0xFF2B1B17) : const Color(0xFFF3E6C8));
    final mane = Path()
      ..moveTo(anchor.dx + (.56 - .5) * kx, anchor.dy + (.14 - .76) * ky)
      ..quadraticBezierTo(anchor.dx + (.72 - .5) * kx, anchor.dy + (.3 - .76) * ky, anchor.dx + (.73 - .5) * kx, anchor.dy + (.62 - .76) * ky);
    canvas.drawPath(mane, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, kx.abs() * .03)
      ..strokeCap = StrokeCap.round
      ..color = white ? const Color(0x663A2A1A) : const Color(0x55FFFFFF));
  }

  @override
  bool shouldRepaint(Chess3DPainter old) => true;
}

// ---------------------------------------------------------------- profiles (radius, height) in squares

const _foot = <(double, double)>[(.34, 0), (.345, .035), (.32, .07), (.26, .105)];

List<(double, double)> _sphere(double r, double cy, double from, double to, int n) => [
      for (var i = 0; i <= n; i++) (r * math.sin(from + (to - from) * i / n), cy - r * math.cos(from + (to - from) * i / n)),
    ];

final _pawn = <(double, double)>[..._foot, (.16, .17), (.12, .29), (.115, .35), (.185, .37), (.185, .395), (.11, .415), ..._sphere(.17, .55, .55, math.pi, 7)];

final _rook = <(double, double)>[..._foot, (.22, .15), (.19, .3), (.19, .45), (.24, .48), (.285, .52), (.285, .72)];

final _knightBase = <(double, double)>[..._foot, (.22, .14), (.2, .16)];

final _bishop = <(double, double)>[..._foot, (.18, .17), (.125, .3), (.12, .42), (.2, .45), (.2, .475), (.125, .5), (.17, .55), (.21, .64), (.2, .73), (.15, .81), (.08, .87), (.0, .9)];

final _queen = <(double, double)>[..._foot, (.2, .17), (.14, .32), (.12, .46), (.2, .49), (.2, .515), (.13, .55), (.16, .64), (.22, .75), (.27, .84), (.27, .88), (.2, .885)];

final _king = <(double, double)>[..._foot, (.2, .17), (.14, .32), (.12, .46), (.2, .49), (.2, .515), (.13, .55), (.17, .64), (.23, .76), (.25, .85), (.2, .89), (.1, .91)];

/// The knight's head, in a unit square (same outline the flat pieces use).
final Path _knightPath = Path()
  ..moveTo(.27, .76)
  ..cubicTo(.3, .5, .4, .46, .46, .36)
  ..lineTo(.38, .38)
  ..lineTo(.28, .5)
  ..lineTo(.24, .44)
  ..cubicTo(.3, .3, .4, .2, .52, .18)
  ..lineTo(.56, .1)
  ..lineTo(.6, .19)
  ..cubicTo(.72, .27, .76, .5, .74, .76)
  ..close();
