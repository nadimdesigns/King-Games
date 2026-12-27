import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';


/// The picture on a game's tile, drawn in code (no image files). [id] is the catalogue id of the game.
class GameCover extends StatelessWidget {
  const GameCover(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context) => IllustrationView(id, fallback: CustomPaint(painter: _CoverPainter(id), size: Size.infinite));
}

class _CoverPainter extends CustomPainter {
  _CoverPainter(this.id);
  final String id;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height * 1.15);
    canvas.save();
    canvas.translate(size.width / 2, size.height * .42);
    canvas.scale(s / 100 * .84);
    switch (id) {
      case 'chess':
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-36, -30, 72, 60), const Radius.circular(6)), Paint()..color = const Color(0x33000000));
        for (var r = 0; r < 4; r++) {
          for (var c = 0; c < 6; c++) {
            canvas.drawRect(Rect.fromLTWH(-36 + c * 12.0, -30 + r * 15.0, 12, 15), Paint()..color = (r + c).isEven ? const Color(0xFFF1DDB5) : const Color(0xFFA9613F));
          }
        }
        // a simple pawn (the real picture replaces this as soon as it is drawn)
        final ivory = Paint()..color = const Color(0xFFF6EAD0);
        canvas.drawCircle(const Offset(0, -26), 8, ivory);
        canvas.drawPath(Path()..moveTo(-6, -19)..lineTo(6, -19)..lineTo(11, 8)..lineTo(-11, 8)..close(), ivory);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-15, 8, 30, 6), const Radius.circular(3)), ivory);
      case 'carrom':
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 70, height: 70), const Radius.circular(5)), Paint()..color = const Color(0xFF6B3A1E));
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 62, height: 62), Paint()..color = const Color(0xFFEFD9A7));
        for (final k in const [Offset(-29, -29), Offset(29, -29), Offset(-29, 29), Offset(29, 29)]) {
          canvas.drawCircle(k, 5.5, Paint()..color = const Color(0xFF14110F));
        }
        canvas.drawCircle(Offset.zero, 17, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFF7A4A2A));
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          canvas.drawCircle(Offset(10 * math.cos(a), 10 * math.sin(a)), 4.2, Paint()..color = i.isEven ? const Color(0xFFFFFBF0) : const Color(0xFF2B1F1C));
        }
        canvas.drawCircle(Offset.zero, 4.2, Paint()..color = const Color(0xFFD9382E));
        canvas.drawCircle(const Offset(16, 24), 6, Paint()..color = const Color(0xFF2E7DD1));
      case 'billiard':
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 78, height: 56), const Radius.circular(10)), Paint()..color = const Color(0xFF5A2E16));
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 68, height: 46), const Radius.circular(6)), Paint()..color = const Color(0xFF1F8F55));
        const balls = [(Offset(-6, -6), Color(0xFFF2C500), '1'), (Offset(8, -10), Color(0xFFD93025), '3'), (Offset(14, 4), Color(0xFF151515), '8'), (Offset(-2, 8), Color(0xFF1F5FD0), '2')];
        for (final (p, col, n) in balls) {
          canvas.drawCircle(p, 7.5, Paint()..color = col);
          canvas.drawCircle(p, 3.6, Paint()..color = Colors.white);
          final tp = TextPainter(text: TextSpan(text: n, style: const TextStyle(color: Colors.black, fontSize: 5, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
          tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
        }
        canvas.drawCircle(const Offset(-24, 8), 7.5, Paint()..color = Colors.white);
        canvas.drawLine(const Offset(-32, 12), const Offset(-60, 24), Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFE8C98A));
      case 'moto':
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 62, height: 76), Paint()..color = const Color(0xFF2B2B30));
        for (var y = -34.0; y < 38; y += 22) {
          canvas.drawRect(Rect.fromLTWH(-1.5, y, 3, 12), Paint()..color = Colors.white70);
        }
        canvas.drawRect(const Rect.fromLTWH(-34, -38, 4, 76), Paint()..color = const Color(0xFFD93025));
        canvas.drawRect(const Rect.fromLTWH(30, -38, 4, 76), Paint()..color = const Color(0xFFD93025));
        canvas.save();
        canvas.translate(0, 8);
        canvas.rotate(.2);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -24, 8, 50), const Radius.circular(4)), Paint()..color = const Color(0xFF111111));
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-9, -8, 18, 28), const Radius.circular(8)), Paint()..color = const Color(0xFFD93025));
        canvas.drawCircle(const Offset(0, -6), 8, Paint()..color = const Color(0xFFFFC21A));
        canvas.restore();
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14, -34, 16, 26), const Radius.circular(4)), Paint()..color = const Color(0xFF1F5FD0));
      case 'cards':
        for (var i = 0; i < 3; i++) {
          canvas.save();
          canvas.translate((i - 1) * 17.0, i == 1 ? -4 : 2);
          canvas.rotate((i - 1) * .24);
          final r = RRect.fromRectAndRadius(const Rect.fromLTWH(-15, -24, 30, 48), const Radius.circular(4));
          canvas.drawRRect(r, Paint()..color = const Color(0xFFFFFDF6));
          canvas.drawRRect(r, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8
            ..color = const Color(0xFF9A8A6A));
          final col = i == 1 ? const Color(0xFF1A1A1A) : const Color(0xFFD93025);
          final tp = TextPainter(text: TextSpan(text: const ['8', '8', '8'][i], style: TextStyle(color: col, fontSize: 14, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
          tp.paint(canvas, const Offset(-12, -22));
          canvas.drawCircle(const Offset(0, 4), 8, Paint()..color = col);
          canvas.restore();
        }
      case 'marriage29':
        for (var i = 0; i < 2; i++) {
          canvas.save();
          canvas.translate(-12 + i * 26.0, i == 0 ? 2 : -2);
          canvas.rotate(-.2 + i * .4);
          final r = RRect.fromRectAndRadius(const Rect.fromLTWH(-17, -27, 34, 54), const Radius.circular(4));
          canvas.drawRRect(r, Paint()..color = const Color(0xFFFFFDF6));
          canvas.drawRRect(r, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8
            ..color = const Color(0xFF9A8A6A));
          final tp = TextPainter(text: TextSpan(text: i == 0 ? 'K' : 'Q', style: const TextStyle(color: Color(0xFFD93025), fontSize: 15, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
          tp.paint(canvas, const Offset(-14, -26));
          final heart = Path()
            ..moveTo(0, 17)
            ..cubicTo(-17, 4, -9, -9, 0, -2)
            ..cubicTo(9, -9, 17, 4, 0, 17)
            ..close();
          canvas.drawPath(heart, Paint()..color = const Color(0xFFD93025));
          canvas.restore();
        }
        canvas.drawCircle(const Offset(26, 24), 15, Paint()..color = const Color(0xFFFFC21A));
        final t29 = TextPainter(text: const TextSpan(text: '29', style: TextStyle(color: Color(0xFF3A1D00), fontSize: 17, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
        t29.paint(canvas, Offset(26 - t29.width / 2, 24 - t29.height / 2));
      case 'archery':
        const cols = [Color(0xFFFFFFFF), Color(0xFF222222), Color(0xFF2F7FD8), Color(0xFFD93025), Color(0xFFFFD21A)];
        for (var i = 0; i < 5; i++) {
          canvas.drawCircle(Offset.zero, 38 - i * 7.5, Paint()..color = cols[i]);
        }
        canvas.drawLine(const Offset(2, -2), const Offset(40, -34), Paint()
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF5A3A1E));
        canvas.drawLine(const Offset(36, -30), const Offset(44, -40), Paint()
          ..strokeWidth = 5
          ..color = const Color(0xFFD93025));
      case 'bounce':
        for (final p in const [Offset(-14, 30), Offset(22, 8), Offset(-26, -10)]) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: 34, height: 7), const Radius.circular(3.5)), Paint()..color = const Color(0xFF4ADE80));
        }
        canvas.drawCircle(const Offset(6, -22), 14, Paint()..shader = const RadialGradient(center: Alignment(-.4, -.4), colors: [Color(0xFFFFB59A), Color(0xFFE5483A), Color(0xFF8A1A12)]).createShader(Rect.fromCircle(center: const Offset(6, -22), radius: 14)));
        canvas.drawArc(Rect.fromCircle(center: const Offset(6, -22), radius: 14), -.6, 1.6, false, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.black38);
      case 'cricket':
        canvas.save();
        canvas.rotate(-.6);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-8, -42, 16, 62), const Radius.circular(5)), Paint()..color = const Color(0xFFE2B470));
        canvas.drawRect(const Rect.fromLTWH(-3.5, 16, 7, 26), Paint()..color = const Color(0xFF5A3A1E));
        canvas.restore();
        canvas.drawCircle(const Offset(22, 20), 11, Paint()..color = const Color(0xFFD22B20));
        canvas.drawArc(Rect.fromCircle(center: const Offset(22, 20), radius: 8), .5, 2.2, false, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white70);
      case 'penalty':
        canvas.drawRect(const Rect.fromLTWH(-34, -30, 68, 40), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = Colors.white);
        for (var x = -30.0; x < 34; x += 8) {
          canvas.drawLine(Offset(x, -30), Offset(x, 10), Paint()..color = Colors.white24);
        }
        for (var y = -22.0; y < 10; y += 8) {
          canvas.drawLine(Offset(-34, y), Offset(34, y), Paint()..color = Colors.white24);
        }
        canvas.drawCircle(const Offset(0, 28), 11, Paint()..color = Colors.white);
        final pent = Path();
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + i * 2 * math.pi / 5;
          final p = Offset(0, 28) + Offset(math.cos(a), math.sin(a)) * 5;
          i == 0 ? pent.moveTo(p.dx, p.dy) : pent.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(pent..close(), Paint()..color = Colors.black87);
      default:
        canvas.drawCircle(Offset.zero, 20, Paint()..color = Colors.white54);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.id != id;
}
