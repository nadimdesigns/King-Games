import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../theme/palette.dart';
import 'tap.dart';

/// Home / Promotion / [Wallet] / Rewards / Profile. Wallet is the raised, gold-ringed button in the middle.
class BwBottomNav extends StatelessWidget {
  const BwBottomNav({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const double _bar = 64, _lift = 26;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final pad = MediaQuery.paddingOf(context).bottom;
    final items = <(IconData, String)>[
      (Icons.home_rounded, context.tr('Home', 'হোম')),
      (Icons.card_giftcard_rounded, context.tr('Promotion', 'প্রমোশন')),
      (Icons.account_balance_wallet_rounded, context.tr('Wallet', 'ওয়ালেট')),
      (Icons.emoji_events_rounded, context.tr('Rewards', 'রিওয়ার্ডস')),
      (Icons.person_rounded, context.tr('Profile', 'প্রোফাইল')),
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
              border: Border(top: BorderSide(color: p.navBorder)),
              boxShadow: [BoxShadow(color: p.shadow, blurRadius: 20, offset: const Offset(0, -4))],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: pad,
          height: _bar,
          child: Row(children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: i == 2
                    ? const SizedBox.shrink()
                    : _Item(icon: items[i].$1, label: items[i].$2, active: index == i, onTap: () => onTap(i)),
              ),
          ]),
        ),
        Positioned.fill(
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(width: 84, child: _Center(label: items[2].$2, active: index == 2, onTap: () => onTap(2))),
          ),
        ),
      ]),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.label, required this.active, required this.onTap});
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return BwTap(
      onTap: onTap,
      scale: .92,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 46,
          height: 30,
          decoration: BoxDecoration(color: active ? p.navActiveBg : Colors.transparent, borderRadius: BorderRadius.circular(15)),
          child: ShaderMask(
            shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD84A), Color(0xFFFF9A00)]).createShader(r),
            blendMode: BlendMode.srcIn,
            child: Icon(icon, size: 26, color: Colors.white),
          ),
        ),
        const SizedBox(height: 2),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, height: 1.2, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: active ? p.navLabelActive : p.navLabel)),
      ]),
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
    final p = context.bw;
    return BwTap(
      onTap: onTap,
      scale: .94,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 62,
          height: 62,
          padding: const EdgeInsets.all(3.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF0A0), Color(0xFFFFB800), Color(0xFFD97A00)]),
            boxShadow: [BoxShadow(color: const Color(0xFFFFB800).withValues(alpha: active ? .75 : .45), blurRadius: active ? 20 : 12, spreadRadius: active ? 1 : 0)],
          ),
          child: Container(
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2547D8), Color(0xFF0A1260)])),
            child: ShaderMask(
              shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE680), Color(0xFFFFA800)]).createShader(r),
              blendMode: BlendMode.srcIn,
              child: const Icon(Icons.account_balance_wallet_rounded, size: 30, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(label, maxLines: 1, style: TextStyle(fontSize: 11, height: 1.2, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: active ? p.navLabelActive : p.navLabel)),
      ]),
    );
  }
}
