import 'package:material_ui/material_ui.dart';

import '../coin_rate.dart';
import '../format.dart';
import '../i18n.dart';
import '../sfx.dart';
import '../state.dart';
import '../widgets/art.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';
import 'play_wallet.dart';

const kPlayBg = [Color(0xFF3A1519), Color(0xFF161315)];
const kPlayPanel = Color(0xFF2A1A1D);
const kPlayBorder = Color(0xFF8A6A3A);
const kGold = Color(0xFFFFC21A);

/// Common frame for every free-to-play game: dark casino backdrop, back button, title, play-coin balance and a "no real money" note.
class PlayScaffold extends StatelessWidget {
  const PlayScaffold({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kPlayBg)),
        child: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(children: [
                  BwTap(onTap: () => Navigator.of(context).maybePop(), child: const SizedBox(width: 44, height: 48, child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26))),
                  Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700))),
                  if (!auth.signedIn)
                    Container(key: const ValueKey('demo_badge'), margin: const EdgeInsets.only(right: 6), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(8)), child: const Text('DEMO', style: TextStyle(color: Color(0xFF1A1200), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .5))),
                  const _SoundButton(),
                  const CoinPill(),
                  const SizedBox(width: 6),
                ]),
              ),
            ),
            Expanded(child: child),
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 2),
              child: Text(
                '${auth.signedIn ? context.tr('Free to play · play coins have no real value', 'ফ্রি গেম · প্লে কয়েনের কোনো আসল মূল্য নেই') : context.tr('Demo mode · no real coins or money', 'ডেমো মোড · কোনো আসল কয়েন বা টাকা নয়')}\n${context.tr('${coinRate(context)} (for reference only)', '${coinRate(context)} (শুধু দেখানোর জন্য)')}',
                key: const ValueKey('coin_rate_note'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 11),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Speaker toggle for the game sounds.
class _SoundButton extends StatelessWidget {
  const _SoundButton();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: Sfx.enabled,
        builder: (context, on, _) => BwTap(
          onTap: () => Sfx.enabled.value = !on,
          child: SizedBox(
            width: 42,
            height: 44,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded, key: ValueKey(on), color: on ? Colors.white : Colors.white54, size: 24),
            ),
          ),
        ),
      );
}

/// Play-coin balance. Tap it to top up to 10,000 (free).
class CoinPill extends StatelessWidget {
  const CoinPill({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: playWallet,
      builder: (context, _) => BwTap(
        onTap: () {
          playWallet.refill();
          showToast(context, context.tr('Play coins topped up to ${groupInt(PlayWallet.start)} (${coinRate(context)}, reference only)', 'প্লে কয়েন ${groupInt(PlayWallet.start)} করা হয়েছে (${coinRate(context)}, শুধু দেখানোর জন্য)'));
        },
        child: Container(
          height: 36,
          padding: const EdgeInsets.fromLTRB(6, 0, 12, 0),
          decoration: BoxDecoration(color: const Color(0xFF1A0B0D), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE3B04B), width: 1.3)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Coin(size: 24),
            const SizedBox(width: 6),
            Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(groupInt(playWallet.coins), key: const ValueKey('coins'), style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.1, fontWeight: FontWeight.w700)),
              Text(coinsInTaka(playWallet.coins), key: const ValueKey('coins_taka'), style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 9.5, height: 1.1, fontWeight: FontWeight.w600)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Dark rounded panel used for the playing area of every game.
class PlayPanel extends StatelessWidget {
  const PlayPanel({super.key, required this.child, this.padding = const EdgeInsets.all(12)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: kPlayPanel, borderRadius: BorderRadius.circular(20), border: Border.all(color: kPlayBorder), boxShadow: const [BoxShadow(color: Color(0x66000020), blurRadius: 14, offset: Offset(0, 6))]),
        child: child,
      );
}

/// "- 100 +" bet picker over a fixed list of stakes.
class BetPicker extends StatelessWidget {
  const BetPicker({super.key, required this.bets, required this.index, required this.onChanged, this.enabled = true});
  final List<int> bets;
  final int index;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, int to) => BwTap(
          onTap: enabled && to >= 0 && to < bets.length ? () => onChanged(to) : null,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF4A1A1F), border: Border.all(color: kPlayBorder)),
            child: Icon(i, color: enabled ? Colors.white : Colors.white38),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(Icons.remove_rounded, index - 1),
      SizedBox(
        width: 96,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(context.tr('BET', 'বেট'), style: const TextStyle(color: Color(0xFFD9C08F), fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 1)),
          Text(groupInt(bets[index]), key: const ValueKey('bet'), style: const TextStyle(color: kGold, fontSize: 20, fontWeight: FontWeight.w800, height: 1.1)),
        ]),
      ),
      btn(Icons.add_rounded, index + 1),
    ]);
  }
}

/// Big rounded action button (gold by default, gold outline when [secondary]). A null [onTap] greys it out.
class PlayButton extends StatelessWidget {
  const PlayButton({super.key, required this.label, required this.onTap, this.height = 52, this.secondary = false});
  final String label;
  final VoidCallback? onTap;
  final double height;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    return BwTap(
      onTap: onTap,
      child: Opacity(
        opacity: off ? .5 : 1,
        child: Container(
          height: height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height / 2),
            gradient: secondary ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE066), Color(0xFFFF9F1A)]),
            color: secondary ? const Color(0xFF4A1A1F) : null,
            border: Border.all(color: secondary ? kPlayBorder : const Color(0xFFFFF3B0), width: 1.4),
          ),
          child: Text(label, style: TextStyle(color: secondary ? Colors.white : const Color(0xFF3A2200), fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: .5)),
        ),
      ),
    );
  }
}

void notEnoughCoins(BuildContext context) =>
    showToast(context, context.tr('Not enough play coins — tap the balance to refill', 'প্লে কয়েন যথেষ্ট নেই — ব্যালেন্সে ট্যাপ করে রিফিল করুন'));
