import 'package:material_ui/material_ui.dart';

import '../admin/admin_screens.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/tap.dart';
import 'sheets.dart';

/// Text of the patch test line under "Staff login".
const kPatchNote = 'Updated by Shorebird patch 1';

/// Replaces the bottom navigation while nobody is signed in: two full-width buttons (Sign in / Sign up).
/// Guests can still open the lobby and play every game in demo mode (free play coins, no real money).
class GuestBar extends StatelessWidget {
  const GuestBar({super.key});

  @override
  Widget build(BuildContext context) {
    final p = BwPalette.darkTheme; // the bottom bar looks the same in light and dark mode
    final pad = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.navBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: p.dark ? p.navBorder.withValues(alpha: .85) : p.navBorder, width: p.dark ? 1.6 : 1)),
        boxShadow: [BoxShadow(color: p.dark ? const Color(0x66FFB400) : p.shadow, blurRadius: p.dark ? 14 : 20, offset: const Offset(0, -3))],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 8 + pad),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (auth.sessionExpired)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(context.tr('Your session ended. Please log in again.', 'আপনার সেশন শেষ হয়েছে। আবার লগইন করুন।'), key: const ValueKey('session_expired'), textAlign: TextAlign.center, style: TextStyle(color: p.danger, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
          Text(context.tr('Demo mode · free play coins, no real money', 'ডেমো মোড · ফ্রি প্লে কয়েন, আসল টাকা নয়'), key: const ValueKey('demo_hint'), textAlign: TextAlign.center, style: TextStyle(color: p.navLabel, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _Btn(key: const ValueKey('guest_signin'), label: context.tr('Sign in', 'সাইন ইন'), filled: false, onTap: () => showAuthSheet(context, register: false))),
            const SizedBox(width: 12),
            Expanded(child: _Btn(key: const ValueKey('guest_signup'), label: context.tr('Sign up', 'সাইন আপ'), filled: true, onTap: () => showAuthSheet(context, register: true))),
          ]),
          BwTap(
            key: const ValueKey('staff_login'),
            onTap: () => AdminEntry.open(context),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), child: Text(context.tr('Staff login', 'স্টাফ লগইন'), style: TextStyle(color: p.textDim, fontSize: 11, decoration: TextDecoration.underline))),
          ),
          // Shows that the Shorebird patch arrived (the first release, 1.0.0+1, does not have this line). Remove after the test.
          Text(kPatchNote, key: const ValueKey('patch_note'), style: TextStyle(color: p.textDim.withValues(alpha: .7), fontSize: 10)),
        ]),
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  const _Btn({super.key, required this.label, required this.filled, required this.onTap});
  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = BwPalette.darkTheme; // the bottom bar looks the same in light and dark mode
    return BwTap(
      onTap: onTap,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: filled
            ? BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.primary),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: Colors.white.withValues(alpha: p.dark ? .35 : .55), width: 1.4),
                boxShadow: [BoxShadow(color: p.primary.last.withValues(alpha: .45), blurRadius: 14, offset: const Offset(0, 5))],
              )
            : BoxDecoration(color: p.secondaryFill, borderRadius: BorderRadius.circular(25), border: Border.all(color: p.secondaryBorder, width: 1.4)),
        child: Text(label, style: TextStyle(color: filled ? p.onPrimary : p.secondaryText, fontSize: 16.5, fontWeight: FontWeight.w700)),
      ),
    );
  }
}
