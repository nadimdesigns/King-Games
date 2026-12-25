import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../admin/admin_screens.dart';
import '../provider/provider_hub.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/background.dart';
import '../widgets/logo.dart';
import '../widgets/motion.dart';
import '../widgets/tap.dart';
import 'sheets.dart';

/// First screen: logo, Login / Register, social shortcuts. Nothing is verified anywhere (demo build).
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  /// Google / Telegram are demo shortcuts. With a real backend there is no account behind them, so use the phone form.
  static void _social(BuildContext context) => GameProviderHub.requiresServerLogin ? showAuthSheet(context, register: false) : auth.signIn();

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Scaffold(
      body: BwBackground(
        rays: true,
        child: Stack(children: [
          const Positioned.fill(child: FloatingCoins()),
          SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const SizedBox(height: 24),
                      Glow(radius: 36, color: const Color(0xFFFF9A1A), child: BwLogo(width: (box.maxWidth * .66).clamp(170.0, 270.0), float: true)),
                      const SizedBox(height: 14),
                      Text('PLAY · ENJOY · WIN', style: TextStyle(color: p.dark ? Colors.white : p.text, fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 1.2)),
                      if (auth.sessionExpired) ...[
                        const SizedBox(height: 16),
                        Text(context.tr('Your session ended. Please log in again.', 'আপনার সেশন শেষ হয়েছে। আবার লগইন করুন।'), key: const ValueKey('session_expired'), textAlign: TextAlign.center, style: TextStyle(color: p.danger, fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                      const SizedBox(height: 40),
                      _PrimaryButton(label: context.tr('Login', 'লগইন'), onTap: () => showAuthSheet(context, register: false)),
                      const SizedBox(height: 14),
                      _OutlineButton(label: context.tr('Register', 'রেজিস্টার'), icon: Icons.person_add_alt_1_rounded, onTap: () => showAuthSheet(context, register: true)),
                      const SizedBox(height: 22),
                      Row(children: [
                        Expanded(child: Divider(color: p.dark ? Colors.white38 : p.border, thickness: 1)),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(context.tr('OR', 'অথবা'), style: TextStyle(color: p.textDim, fontSize: 12, fontWeight: FontWeight.w600))),
                        Expanded(child: Divider(color: p.dark ? Colors.white38 : p.border, thickness: 1)),
                      ]),
                      const SizedBox(height: 18),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        _Social(onTap: () => _social(context), bg: Colors.white, child: const _GoogleG()),
                        const SizedBox(width: 18),
                        _Social(onTap: () => _social(context), bg: const Color(0xFFDDF1FF), child: const Icon(Icons.send_rounded, color: Color(0xFF229ED9), size: 24)),
                        const SizedBox(width: 18),
                        _Social(onTap: () => showAuthSheet(context, register: false), bg: const Color(0xFF0B1033), child: const Icon(Icons.phone_rounded, color: Colors.white, size: 24)),
                      ]),
                      const SizedBox(height: 26),
                      Text(context.tr('Trusted & Secure Betting Platform', 'বিশ্বস্ত ও নিরাপদ বেটিং প্ল্যাটফর্ম'), textAlign: TextAlign.center, style: TextStyle(color: p.dark ? Colors.white : p.text, fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(context.tr('18+ only · Play responsibly', '১৮+ · দায়িত্বের সাথে খেলুন'), textAlign: TextAlign.center, style: TextStyle(color: p.textDim, fontSize: 11)),
                      const SizedBox(height: 6),
                      BwTap(
                        key: const ValueKey('staff_login'),
                        onTap: () => AdminEntry.open(context),
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Text(context.tr('Staff login', 'স্টাফ লগইন'), style: TextStyle(color: p.textDim, fontSize: 11.5, decoration: TextDecoration.underline))),
                      ),
                      const SizedBox(height: 20),
                    ]),
                  ),
                ),
              );
            }),
          ),
        ]),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return BwTap(
      onTap: onTap,
      child: Container(
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.primary),
          borderRadius: BorderRadius.circular(27),
          border: Border.all(color: Colors.white.withValues(alpha: p.dark ? .35 : .55), width: 1.4),
          boxShadow: [BoxShadow(color: p.primary.last.withValues(alpha: .5), blurRadius: 18, offset: const Offset(0, 7))],
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return BwTap(
      onTap: onTap,
      child: Container(
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.secondaryFill, borderRadius: BorderRadius.circular(27), border: Border.all(color: p.secondaryBorder, width: 1.4)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: p.secondaryText, size: 22),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: p.secondaryText, fontSize: 18, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

class _Social extends StatelessWidget {
  const _Social({required this.child, required this.bg, required this.onTap});
  final Widget child;
  final Color bg;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return BwTap(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))]),
        child: child,
      ),
    );
  }
}

class _GoogleG extends StatelessWidget {
  const _GoogleG();
  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const SweepGradient(
        center: Alignment(0, 0),
        colors: [Color(0xFF4285F4), Color(0xFF34A853), Color(0xFFFBBC05), Color(0xFFEA4335), Color(0xFF4285F4)],
        stops: [0, .3, .5, .75, 1],
      ).createShader(r),
      blendMode: BlendMode.srcIn,
      child: const Text('G', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)),
    );
  }
}
