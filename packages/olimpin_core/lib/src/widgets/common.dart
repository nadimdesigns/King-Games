import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'glass.dart';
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
        color: color ?? p.surface.withValues(alpha: .66),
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
          border: Border.all(color: Colors.white.withValues(alpha: .5), width: 1.1),
          boxShadow: [BoxShadow(color: cs.last.withValues(alpha: .45), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height / 2),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)]), // glass highlight across the top half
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
                : BwTap(onTap: onBack, child: Center(child: Glass(radius: 20, child: SizedBox(width: 40, height: 40, child: Icon(Icons.arrow_back_rounded, color: p.text, size: 22))))),
          ),
          Expanded(child: Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 20, fontWeight: FontWeight.w700))),
          SizedBox(width: 48, child: trailing == null ? null : Center(child: Glass(radius: 20, child: SizedBox(width: 40, height: 40, child: Center(child: trailing))))),
        ]),
      ),
    );
  }
}

void showToast(BuildContext context, String message, {Duration duration = const Duration(seconds: 2)}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(message), duration: duration));
}
