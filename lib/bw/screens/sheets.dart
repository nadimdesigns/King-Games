import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';

import '../state.dart';

/// Shared bottom-sheet chrome: drag handle, title, keyboard-aware padding.
Future<T?> _sheet<T>(BuildContext context, {required String title, required Widget Function(BuildContext) body}) {
  final dark = context.bw.dark;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true, // above the bottom bar even when opened from inside the Home tab's own Navigator
    showDragHandle: false,
    // dark mode: a floating dark-glass card instead of the flat sheet
    backgroundColor: dark ? Colors.transparent : null,
    elevation: dark ? 0 : null,
    builder: (ctx) {
      final p = ctx.bw;
      final content = SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: p.border, borderRadius: BorderRadius.circular(3)))),
              const SizedBox(height: 16),
              Text(title, style: TextStyle(color: p.text, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              body(ctx),
            ]),
          ),
        ),
      );
      if (!p.dark) return content;
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(10, 0, 10, 10 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: GlassPanel(
            radius: 28,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: p.border, borderRadius: BorderRadius.circular(3)))),
                const SizedBox(height: 16),
                Text(title, style: TextStyle(color: p.text, fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                body(ctx),
              ]),
            ),
          ),
        ),
      );
    },
  );
}

// ---------------------------------------------------------------- Settings

Future<void> showSettingsSheet(BuildContext context) {
  return _sheet(context, title: context.tr('Settings', 'সেটিংস'), body: (_) => const _SettingsBody());
}

class _SettingsBody extends StatelessWidget {
  const _SettingsBody();

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    TextStyle label() => TextStyle(color: p.textDim, fontSize: 12.5, fontWeight: FontWeight.w600);
    return ListenableBuilder(
      listenable: Listenable.merge([bwThemeMode, langMode]),
      builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('Appearance', 'থিম'), style: label()),
        const SizedBox(height: 8),
        _Segments<ThemeMode>(
          value: bwThemeMode.value,
          onChanged: (v) => bwThemeMode.value = v,
          options: [
            (ThemeMode.system, context.tr('System', 'সিস্টেম')),
            (ThemeMode.light, context.tr('Light', 'লাইট')),
            (ThemeMode.dark, context.tr('Dark', 'ডার্ক')),
          ],
        ),
        const SizedBox(height: 18),
        Text(context.tr('Language', 'ভাষা'), style: label()),
        const SizedBox(height: 8),
        _Segments<LangMode>(
          value: langMode.value,
          onChanged: (v) => langMode.value = v,
          options: const [(LangMode.design, 'Default'), (LangMode.en, 'English'), (LangMode.bn, 'বাংলা')],
        ),
      ]),
    );
  }
}

class _Segments<T> extends StatelessWidget {
  const _Segments({required this.value, required this.options, required this.onChanged});
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.border)),
      child: Row(children: [
        for (final (v, text) in options)
          Expanded(
            child: BwTap(
              onTap: () => onChanged(v),
              scale: .97,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: v == value ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.chipActive) : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: v == value ? p.onPrimary : p.chipIdleText)),
              ),
            ),
          ),
      ]),
    );
  }
}
