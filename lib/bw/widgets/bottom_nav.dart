import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../theme/palette.dart';
import 'motion.dart';
import 'tap.dart';

/// Home / Promotion / [Wallet] / Rewards / Profile. Wallet is the gold-ringed button that rises out of the middle of the bar.
class BwBottomNav extends StatelessWidget {
  const BwBottomNav({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const double _bar = 68, _lift = 26;
  static const _icons = ['home', 'promo', 'wallet', 'rewards', 'profile'];

  @override
  Widget build(BuildContext context) {
    final p = BwPalette.darkTheme; // the bottom bar looks the same in light and dark mode
    final pad = MediaQuery.paddingOf(context).bottom;
    final labels = [
      context.tr('Home', 'হোম'),
      context.tr('Promotion', 'প্রমোশন'),
      context.tr('Wallet', 'ওয়ালেট'),
      context.tr('Rewards', 'রিওয়ার্ডস'),
      context.tr('Profile', 'প্রোফাইল'),
    ];

    return SizedBox(
      height: _bar + _lift + pad,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _bar + pad,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: p.navBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(top: BorderSide(color: p.dark ? p.navBorder.withValues(alpha: .85) : p.navBorder, width: p.dark ? 1.6 : 1)),
              boxShadow: [BoxShadow(color: p.dark ? const Color(0x66FFB400) : p.shadow, blurRadius: p.dark ? 14 : 20, offset: const Offset(0, -3))],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: pad,
          height: _bar,
          child: Row(children: [
            for (var i = 0; i < 5; i++) ...[
              if (i > 0) Container(width: 1, height: 44, margin: const EdgeInsets.only(top: 6), color: (p.dark ? Colors.white : p.navLabel).withValues(alpha: .16)),
              Expanded(
                child: i == 2 ? const SizedBox.shrink() : _Item(icon: _icons[i], label: labels[i], active: index == i, onTap: () => onTap(i)),
              ),
            ],
          ]),
        ),
        Positioned.fill(
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(width: 96, child: _Center(label: labels[2], active: index == 2, onTap: () => onTap(2))),
          ),
        ),
      ]),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.label, required this.active, required this.onTap});
  final String icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = BwPalette.darkTheme; // the bottom bar looks the same in light and dark mode
    return BwTap(
      onTap: onTap,
      scale: .92,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(
            height: 30,
            child: AnimatedScale(
              scale: active ? 1.22 : 1,
              duration: const Duration(milliseconds: 380),
              curve: Curves.elasticOut,
              child: active
                  ? Floaty(amplitude: 1.6, period: const Duration(milliseconds: 1800), child: Image.asset('assets/bw/nav_$icon.png', fit: BoxFit.contain, excludeFromSemantics: true))
                  : Image.asset('assets/bw/nav_$icon.png', fit: BoxFit.contain, excludeFromSemantics: true),
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 2.5,
            width: active ? 34 : 0,
            margin: const EdgeInsets.only(top: 3, bottom: 1),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0x00FFC21A), Color(0xFFFFC21A), Color(0x00FFC21A)]),
              borderRadius: BorderRadius.circular(2),
              boxShadow: const [BoxShadow(color: Color(0xAAFFC21A), blurRadius: 6)],
            ),
          ),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w600, color: active ? p.navLabelActive : p.navLabel)),
        ]),
      ),
    );
  }
}

class _Center extends StatelessWidget {
  const _Center({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = BwPalette.darkTheme; // the bottom bar looks the same in light and dark mode
    return BwTap(
      onTap: onTap,
      scale: .94,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Glow(
          radius: 16,
          child: Container(
          width: 58,
          height: 58,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF0A0), Color(0xFFFFB800), Color(0xFFD97A00)]),
            boxShadow: [BoxShadow(color: const Color(0xFFFFB800).withValues(alpha: active ? .8 : .5), blurRadius: active ? 20 : 12)],
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A1A1F), Color(0xFF1A0B0D)])),
            child: Floaty(amplitude: 1.5, period: const Duration(milliseconds: 2200), child: Image.asset('assets/bw/nav_wallet.png', width: 32, excludeFromSemantics: true)),
          ),
        )),
        const SizedBox(height: 4),
        Text(label, maxLines: 1, style: TextStyle(fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w600, color: active ? p.navLabelActive : p.navLabel)),
      ]),
    );
  }
}
