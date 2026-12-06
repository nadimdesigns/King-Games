import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A tap target that reacts on finger-DOWN (scales to 0.97 at once, like an iOS control) and fires on finger-UP with a light haptic.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap, this.haptic = true});
  final Widget child;
  final VoidCallback onTap;
  final bool haptic;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: () {
        if (widget.haptic) HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: AnimatedOpacity(opacity: _down ? 0.85 : 1, duration: const Duration(milliseconds: 90), child: widget.child),
      ),
    );
  }
}

/// The white card used everywhere (full white in light mode, white at 12 % in dark mode: same rule as the real app).
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.tint});
  final Widget child;
  final EdgeInsets padding;
  final Color? tint;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint ?? (dark ? const Color(0x1FFFFFFF) : Colors.white),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
