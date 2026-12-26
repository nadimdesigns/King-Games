import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../theme/palette.dart';
import 'motion.dart';
import 'tap.dart';

/// Home / Scores / Profile.
class BwBottomNav extends StatelessWidget {
  const BwBottomNav({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const double _bar = 68;
  static const _icons = [Icons.home_rounded, Icons.emoji_events_rounded, Icons.person_rounded];

  @override
  Widget build(BuildContext context) {
    final p = BwPalette.darkTheme; // the bottom bar looks the same in light and dark mode
    final pad = MediaQuery.paddingOf(context).bottom;
    final labels = [
      context.tr('Home', 'হোম'),
      context.tr('Scores', 'স্কোর'),
      context.tr('Profile', 'প্রোফাইল'),
    ];
    return SizedBox(
      height: _bar + pad,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.navBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: p.navBorder.withValues(alpha: .85), width: 1.6)),
          boxShadow: const [BoxShadow(color: Color(0x66FFB400), blurRadius: 14, offset: Offset(0, -3))],
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: pad),
          child: Row(children: [
            for (var i = 0; i < 3; i++) Expanded(child: _Item(icon: _icons[i], label: labels[i], active: index == i, onTap: () => onTap(i))),
          ]),
        ),
      ),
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
    final p = BwPalette.darkTheme;
    final color = active ? p.navLabelActive : p.navLabel;
    return BwTap(
      onTap: onTap,
      scale: .92,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(
            height: 30,
            child: AnimatedScale(
              scale: active ? 1.2 : 1,
              duration: const Duration(milliseconds: 380),
              curve: Curves.elasticOut,
              child: active ? Floaty(amplitude: 1.6, period: const Duration(milliseconds: 1800), child: Icon(icon, size: 28, color: color)) : Icon(icon, size: 28, color: color),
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
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w600, color: color)),
        ]),
      ),
    );
  }
}
