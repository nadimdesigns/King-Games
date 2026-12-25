import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../state.dart';
import '../theme/palette.dart';
import 'tap.dart';

/// Rounded surface with the theme's border and soft shadow.
class BwCard extends StatelessWidget {
  const BwCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.radius = 20, this.color});
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? p.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.border),
        boxShadow: [BoxShadow(color: p.shadow, blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Pill button with a gradient fill. `colors` defaults to the theme's primary gradient.
class GradientButton extends StatelessWidget {
  const GradientButton({super.key, required this.label, required this.onTap, this.icon, this.colors, this.height = 52, this.foreground, this.fontSize = 17});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final List<Color>? colors;
  final double height;
  final Color? foreground; // null: the theme's onPrimary for the default gradient, white for a custom one
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final cs = colors ?? p.primary;
    final fg = foreground ?? (colors == null ? p.onPrimary : Colors.white);
    return BwTap(
      onTap: onTap,
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cs),
          borderRadius: BorderRadius.circular(height / 2),
          border: Border.all(color: Colors.white.withValues(alpha: .28)),
          boxShadow: [BoxShadow(color: cs.last.withValues(alpha: .45), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, color: fg, size: fontSize + 4), const SizedBox(width: 8)],
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(color: fg, fontSize: fontSize, fontWeight: FontWeight.w700)))), // long (Bangla) labels shrink instead of overflowing
        ]),
      ),
    );
  }
}

/// Back arrow + centred title + optional trailing widget, as at the top of Games / Wallet / Profile.
class BwPageHeader extends StatelessWidget {
  const BwPageHeader({super.key, required this.title, this.onBack, this.trailing});
  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          SizedBox(
            width: 48,
            child: onBack == null
                ? null
                : BwTap(onTap: onBack, child: SizedBox(height: 48, child: Icon(Icons.arrow_back_rounded, color: p.text, size: 26))),
          ),
          Expanded(child: Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 20, fontWeight: FontWeight.w700))),
          SizedBox(width: 48, child: trailing),
        ]),
      ),
    );
  }
}

/// The wallet pill in the Home header: wallet icon, balance and a gold "+" that opens Deposit.
class BalancePill extends StatelessWidget {
  const BalancePill({super.key, required this.onPlus});
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: wallet,
      builder: (context, _) => BwTap(
        onTap: () => currentTab.value = 2,
        child: Container(
          height: 36,
          padding: const EdgeInsets.only(left: 9, right: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF1A0B0D),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE3B04B), width: 1.4),
            boxShadow: const [BoxShadow(color: Color(0x66E3B04B), blurRadius: 8)],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/bw/nav_wallet.png', width: 22, excludeFromSemantics: true),
            const SizedBox(width: 6),
            Text('৳ ${money(wallet.balance)}', style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w500)),
            const SizedBox(width: 8),
            BwTap(
              onTap: onPlus,
              child: Container(
                width: 27,
                height: 27,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE14D), Color(0xFFFFA800)])),
                child: const Icon(Icons.add_rounded, size: 20, color: Color(0xFF1A1200)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

void showToast(BuildContext context, String message, {Duration duration = const Duration(seconds: 2)}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(message), duration: duration));
}
