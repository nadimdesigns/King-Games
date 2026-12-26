import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';
import 'referral_screen.dart';

/// Not in the mock-ups: a simple list of offers in the same style. Claiming credits a demo bonus to the wallet.
class PromotionScreen extends StatefulWidget {
  const PromotionScreen({super.key});
  @override
  State<PromotionScreen> createState() => _PromotionScreenState();
}

class _PromotionScreenState extends State<PromotionScreen> {
  final _claimed = <String>{};

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final promos = <_Promo>[
      _Promo('welcome', context.tr('Welcome Gift', 'ওয়েলকাম গিফট'), context.tr('A ৳100 bonus for joining KING GAMES.', 'KING GAMES-এ যোগ দেওয়ার জন্য ৳১০০ বোনাস।'), '🎁', const [Color(0xFFB650F7), Color(0xFF5B1FD8)], 100),
      _Promo('weekend', context.tr('Weekend Reload', 'উইকেন্ড রিলোড'), context.tr('Claim ৳200 extra every weekend.', 'প্রতি সপ্তাহান্তে ৳২০০ অতিরিক্ত।'), '🔥', const [Color(0xFFFF8A1F), Color(0xFFD7263D)], 200),
      _Promo('refer', context.tr('Refer & Earn', 'রেফার করুন ও আয় করুন'), context.tr('Invite friends with your code and earn coins when they make their first deposit.', 'আপনার কোডে বন্ধুদের আমন্ত্রণ জানান; তারা প্রথম জমা দিলে কয়েন পান।'), '🤝', const [Color(0xFF22C55E), Color(0xFF0B6B3A)], 0),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BwBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
            BwPageHeader(title: context.tr('Promotion', 'প্রমোশন')),
            const SizedBox(height: 6),
            for (final promo in promos) ...[
              _PromoCard(
                promo: promo,
                claimed: _claimed.contains(promo.id),
                onTap: () {
                  if (promo.reward == 0) {
                    showReferralScreen(context);
                  } else if (_claimed.add(promo.id)) {
                    wallet.addBonus(promo.reward.toDouble());
                    setState(() {});
                    showToast(context, context.tr('${bdt(promo.reward.toDouble(), decimals: 0)} bonus added (demo)', '${bdt(promo.reward.toDouble(), decimals: 0)} বোনাস যোগ হয়েছে (ডেমো)'));
                  }
                },
              ),
              const SizedBox(height: 14),
            ],
            Center(child: Text(context.tr('Bonuses here are demo credits only.', 'এখানকার বোনাস শুধুমাত্র ডেমো।'), style: TextStyle(color: p.textDim, fontSize: 11.5))),
          ]),
        ),
      ),
    );
  }
}

class _Promo {
  const _Promo(this.id, this.title, this.text, this.emoji, this.colors, this.reward);
  final String id, title, text, emoji;
  final List<Color> colors;
  final int reward;
}

class _PromoCard extends StatelessWidget {
  const _PromoCard({required this.promo, required this.claimed, required this.onTap});
  final _Promo promo;
  final bool claimed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 150), // grows when the text wraps onto more lines
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: promo.colors),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: .4), width: 1.5),
        boxShadow: [BoxShadow(color: promo.colors.last.withValues(alpha: .4), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Stack(fit: StackFit.passthrough, children: [
        Positioned(right: 10, bottom: -6, child: Text(promo.emoji, style: const TextStyle(fontSize: 76, height: 1.1))),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(promo.title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              SizedBox(width: 190, child: Text(promo.text, style: TextStyle(color: Colors.white.withValues(alpha: .9), fontSize: 12, height: 1.35))),
            ]),
            BwTap(
              onTap: claimed ? null : onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                decoration: BoxDecoration(
                  gradient: claimed ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE96A), Color(0xFFFFB400)]),
                  color: claimed ? Colors.white24 : null,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  claimed ? context.tr('Claimed', 'নেওয়া হয়েছে') : (promo.reward == 0 ? context.tr('Invite', 'আমন্ত্রণ') : context.tr('Claim', 'গ্রহণ করুন')),
                  style: TextStyle(color: claimed ? Colors.white70 : const Color(0xFF3A2200), fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
