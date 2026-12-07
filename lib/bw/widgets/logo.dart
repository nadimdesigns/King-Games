import 'package:material_ui/material_ui.dart';

import 'art.dart';

/// "BETWIN99" - phoenix emblem, two-tone italic wordmark, three stars. [width] is the emblem width; everything scales from it.
class BwLogo extends StatelessWidget {
  const BwLogo({super.key, this.width = 150, this.compact = false});
  final double width;

  /// Compact = the small header version (emblem and wordmark only, tighter).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // Poppins Black is wide (~1em per capital), so the 8-letter wordmark is sized from the emblem width and may scale down to fit.
    final fs = width * (compact ? .21 : .19);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(width: width, height: width * .85, child: const CustomPaint(painter: PhoenixPainter())),
      Transform.translate(
        offset: Offset(0, -width * (compact ? .10 : .12)),
        child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            _Outlined('BET', fs, const [Color(0xFFFFFFFF), Color(0xFFBFE0FF)], const Color(0xFF0A2A9E)),
            SizedBox(width: fs * .06),
            _Outlined('WIN99', fs, const [Color(0xFFFFF4A8), Color(0xFFFFC21A), Color(0xFFE08A00)], const Color(0xFF7A2A00)),
          ]),
          if (!compact)
            Padding(
              padding: EdgeInsets.only(top: fs * .02),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final s in [.62, .8, .62]) Icon(Icons.star_rounded, size: fs * s, color: const Color(0xFFFFC21A)),
              ]),
            ),
        ])),
      ),
    ]);
  }
}

class _Outlined extends StatelessWidget {
  const _Outlined(this.text, this.size, this.fill, this.stroke);
  final String text;
  final double size;
  final List<Color> fill;
  final Color stroke;

  TextStyle _style({Paint? foreground, Color? color}) => TextStyle(
        fontFamily: 'Poppins',
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w900,
        fontSize: size,
        height: 1,
        letterSpacing: -size * .02,
        foreground: foreground,
        color: color,
      );

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Text(text, style: _style(foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = size * .16..strokeJoin = StrokeJoin.round..color = stroke)),
      ShaderMask(
        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fill).createShader(r),
        blendMode: BlendMode.srcIn,
        child: Text(text, style: _style(color: Colors.white)),
      ),
    ]);
  }
}
