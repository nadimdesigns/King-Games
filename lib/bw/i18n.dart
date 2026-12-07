import 'package:material_ui/material_ui.dart';

/// `design` reproduces the mock-ups: most screens in English, Wallet / Profile in Bangla. `en` / `bn` force one language everywhere.
enum LangMode { design, en, bn }

final ValueNotifier<LangMode> langMode = ValueNotifier(LangMode.design);

/// Sits above the MaterialApp so every route (sheets and dialogs too) rebuilds when the language changes.
class LangScope extends InheritedNotifier<ValueNotifier<LangMode>> {
  const LangScope({super.key, required ValueNotifier<LangMode> mode, required super.child}) : super(notifier: mode);

  static LangMode of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LangScope>()?.notifier?.value ?? LangMode.design;
}

extension BwTr on BuildContext {
  /// Pass both languages inline. `bnByDefault` marks the strings the mock-up shows in Bangla.
  String tr(String en, String bn, {bool bnByDefault = false}) {
    switch (LangScope.of(this)) {
      case LangMode.en:
        return en;
      case LangMode.bn:
        return bn;
      case LangMode.design:
        return bnByDefault ? bn : en;
    }
  }
}
