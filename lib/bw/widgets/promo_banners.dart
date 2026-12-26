import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/games.dart';
import '../games/illustrate.dart' show IllustrationView;
import '../games/render3d.dart' show lighten, darken;
import '../i18n.dart';
import '../screens/games_screen.dart' show openGame;
import 'glass.dart';
import 'tap.dart';

class _Promo {
  const _Promo(this.gameId, this.art, this.badge, this.titleEn, this.titleBn, this.subEn, this.subBn, this.colors, {this.artScale = 1});
  final String gameId, art, badge, titleEn, titleBn, subEn, subBn;
  final List<Color> colors;
  final double artScale;
}

const _promos = [
  _Promo('moto', 'i_moto', 'HOT', 'Moto GP', 'মোটো জিপি', 'Tilt to steer · hold to brake', 'কাত করে চালান · চেপে ধরে ব্রেক', [Color(0xFF7B3FF2), Color(0xFFD23CC8)], artScale: 1.05),
  _Promo('cricket', 'i_cricket', 'HOT', 'Cricket', 'ক্রিকেট', 'Time it right, hit it big', 'সময় মিলিয়ে বড় শট খেলুন', [Color(0xFFFF8A1F), Color(0xFFE5361B)]),
  _Promo('marriage29', 'i_marriage29', 'NEW', '29 Cards', '২৯ কার্ড', 'The classic trick-taking game', 'ক্লাসিক তাসের খেলা', [Color(0xFF1F7AE0), Color(0xFF3B3FD0)]),
];

/// Three premium banners that slide on their own, 3 : 1. Tap one to open its game; touching it holds the slide for a moment.
class PromoBanners extends StatefulWidget {
  const PromoBanners({super.key});
  @override
  State<PromoBanners> createState() => _PromoBannersState();
}

class _PromoBannersState extends State<PromoBanners> {
  final _page = PageController();
  Timer? _timer;
  int _index = 0;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_held || !mounted || !_page.hasClients) return;
      _page.animateToPage((_index + 1) % _promos.length, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      key: const ValueKey('promo_banners'),
      aspectRatio: 3,
      child: Listener(
        onPointerDown: (_) => _held = true,
        onPointerUp: (_) => _held = false,
        onPointerCancel: (_) => _held = false,
        child: Stack(children: [
          PageView.builder(
            controller: _page,
            itemCount: _promos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => _Banner(_promos[i]),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 7,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _promos.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  width: i == _index ? 16 : 5,
                  height: 5,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: Colors.white.withValues(alpha: i == _index ? .95 : .45)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.p);
  final _Promo p;

  @override
  Widget build(BuildContext context) {
    final game = gameById(p.gameId);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: BwTap(
        scale: .97,
        onTap: () => openGame(context, game),
        child: LayoutBuilder(builder: (context, c) {
          final h = c.maxHeight;
          return ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(fit: StackFit.expand, children: [
              DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [lighten(p.colors.first, .06), darken(p.colors.last, .12)]))),
              // soft light blobs
              Positioned(right: -h * .2, top: -h * .55, child: Container(width: h * 1.5, height: h * 1.5, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Colors.white.withValues(alpha: .34), Colors.white.withValues(alpha: 0)])))),
              Positioned(left: -h * .3, bottom: -h * .7, child: Container(width: h * 1.3, height: h * 1.3, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [lighten(p.colors.last, .3).withValues(alpha: .35), Colors.transparent])))),
              // the 3D picture, a little bigger than the banner so it pops out
              Positioned(right: h * .08, top: -h * .08 * p.artScale, bottom: h * .02, width: h * 1.18 * p.artScale, child: RepaintBoundary(child: IllustrationView(p.art, fallback: const SizedBox.shrink()))),
              Positioned(
                left: 16,
                top: 0,
                bottom: 0,
                width: c.maxWidth * .56,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .22), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white.withValues(alpha: .4), width: .8)),
                    child: Text(p.badge, style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: .8)),
                  ),
                  const SizedBox(height: 5),
                  Text(context.tr(p.titleEn, p.titleBn), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900, height: 1.05, shadows: [Shadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 2))])),
                  const SizedBox(height: 3),
                  Text(context.tr(p.subEn, p.subBn), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: .9), fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.2)),
                  const SizedBox(height: 7),
                  Glass(
                    radius: 14,
                    blur: 0,
                    strength: 1.5,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.play_arrow_rounded, size: 15, color: Colors.white),
                      const SizedBox(width: 2),
                      Text(context.tr('Play', 'খেলুন'), style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ]),
              ),
              // glossy edge
              IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withValues(alpha: .35), width: 1)))),
            ]),
          );
        }),
      ),
    );
  }
}
