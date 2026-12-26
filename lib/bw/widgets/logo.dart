import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';


/// The Olimpin emblem (transparent artwork, `assets/bw/logo.png`) at [width] x [width]. With [float] it bobs gently.
class BwLogo extends StatelessWidget {
  const BwLogo({super.key, this.width = 150, this.float = false});
  final double width;
  final bool float;

  @override
  Widget build(BuildContext context) {
    final img = Image.asset('assets/bw/logo.png', width: width, height: width, fit: BoxFit.contain, filterQuality: FilterQuality.medium, semanticLabel: 'Olimpin');
    if (!float) return img;
    return Floaty(amplitude: width * .025, period: const Duration(milliseconds: 3600), child: img);
  }
}
