import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// News items shown in the yellow strip at the top of Home (Bangla). Edit here to change what scrolls by.
const List<String> kNewsItems = [
  'নতুন আপডেট এসেছে! হোমে নিচে টেনে সর্বশেষ আপডেট নিন।',
  'অফার: নতুন রেজিস্ট্রেশনে ১০০% বোনাস প্লে কয়েন।',
  'দৈনিক ডিপোজিট অফার: প্রতিদিন ডিপোজিটে আকর্ষণীয় পুরস্কার।',
  'বন্ধুকে রেফার করুন, দুজনেই বোনাস কয়েন পান।',
  'সব গেম ফ্রি প্লে কয়েনে খেলুন, কোনো আসল টাকা লাগে না।',
];

const Color kNewsYellow = Color(0xFFFFD33D);
const Color kNewsInk = Color(0xFF16100A);

/// Yellow strip along the very top edge (it also fills the status bar): a black "ব্রেকিং" tag and the news text scrolling
/// right to left, forever. The status bar icons are dark here so they stay readable on the yellow.
class NewsTicker extends StatefulWidget {
  const NewsTicker({super.key, this.items = kNewsItems, this.pixelsPerSecond = 46});
  final List<String> items;
  final double pixelsPerSecond;

  @override
  State<NewsTicker> createState() => _NewsTickerState();
}

class _NewsTickerState extends State<NewsTicker> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _t = 0; // seconds since start

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => setState(() => _t = d.inMicroseconds / 1e6))..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    const style = TextStyle(
      fontFamily: 'AnekBangla',
      fontVariations: [FontVariation('wght', 700), FontVariation('wdth', 100)], // variable font: bold, normal width
      color: kNewsInk,
      fontSize: 15.5,
      fontWeight: FontWeight.w700,
      height: 1.25,
    );
    final text = widget.items.join('      ●      ');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light),
      child: Container(
        key: const ValueKey('news_ticker'),
        color: kNewsYellow,
        padding: EdgeInsets.only(top: top),
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(children: [
              Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: kNewsInk, borderRadius: BorderRadius.circular(9)),
                child: const Text('ব্রেকিং', style: TextStyle(fontFamily: 'AnekBangla', fontVariations: [FontVariation('wght', 800), FontVariation('wdth', 100)], color: kNewsYellow, fontSize: 15, fontWeight: FontWeight.w800, height: 1.25)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ClipRect(
                  child: LayoutBuilder(builder: (context, box) {
                    // One copy of the text follows the other, so there is never an empty strip while it wraps around.
                    final w = (TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout()).width + 80;
                    final shift = (_t * widget.pixelsPerSecond) % w;
                    Widget copy(double dx) => Positioned(left: dx, top: 0, bottom: 0, width: w, child: Align(alignment: Alignment.centerLeft, child: Text(text, maxLines: 1, softWrap: false, style: style)));
                    return Stack(children: [
                      copy(-shift),
                      copy(w - shift),
                      if (w < box.maxWidth) copy(2 * w - shift),
                    ]);
                  }),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
