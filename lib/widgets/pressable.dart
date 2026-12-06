import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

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
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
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

/// The card: `--card` fill + 1 px `--border` (Hisab Nikash has no shadows). `kind` gives the blue revenue tint or the red expense / due tint.
enum CardKind { plain, revenue, expense }

class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.kind = CardKind.plain});
  final Widget child;
  final EdgeInsets padding;
  final CardKind kind;
  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    final gradient = switch (kind) { CardKind.revenue => T.revenueGradient, CardKind.expense => T.expenseGradient, _ => null };
    final border = switch (kind) { CardKind.revenue => T.revenueBorder, CardKind.expense => T.expenseBorder, _ => T.border };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: gradient == null ? T.card : null,
        gradient: gradient == null ? null : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: gradient),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
