import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/presentation/screens/study_hall/hall_item_picture.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

/// The moment an item unlocks: the room goes dark, light turns slowly behind
/// the item itself, and a bar shows how far the next item is. True =
/// «بپوشش». [totalSeconds] is all study so far (for the next item);
/// without [premium] the next one is never a premium item.
Future<bool?> showWardrobeUnlock(
  BuildContext context, {
  required HallMochi look,
  required HallSlot slot,
  required HallItem item,
  required int others,
  int? totalSeconds,
  bool premium = false,
}) {
  final still = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: Duration(milliseconds: still ? 0 : 380),
    pageBuilder: (context, _, __) => _UnlockPage(
      look: look,
      slot: slot,
      item: item,
      others: others,
      next: _nextItem(totalSeconds ?? item.hours * 3600, premium: premium),
      totalSeconds: totalSeconds ?? item.hours * 3600,
      still: still,
    ),
    transitionBuilder: (context, a, _, child) => FadeTransition(opacity: a, child: child),
  );
}

/// The cheapest item still locked after [total] seconds of study.
({HallSlot slot, HallItem item})? _nextItem(int total, {required bool premium}) {
  ({HallSlot slot, HallItem item})? best;
  for (final e in hallWardrobe.entries) {
    for (final i in e.value) {
      if (i.hours * 3600 <= total || (i.premium && !premium)) continue;
      if (best == null || i.hours < best.item.hours) best = (slot: e.key, item: i);
    }
  }
  return best;
}

const _night = Color(0xFF10111F);
const _gold = Color(0xFFFFD27A);
const _muted = Color(0xFF8B8FB8);

class _UnlockPage extends StatefulWidget {
  const _UnlockPage({
    required this.look,
    required this.slot,
    required this.item,
    required this.others,
    required this.next,
    required this.totalSeconds,
    required this.still,
  });

  final HallMochi look;
  final HallSlot slot;
  final HallItem item;
  final int others;
  final ({HallSlot slot, HallItem item})? next;
  final int totalSeconds;
  final bool still;

  @override
  State<_UnlockPage> createState() => _UnlockPageState();
}

class _UnlockPageState extends State<_UnlockPage> with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    if (widget.still) {
      _pop.value = 1;
    } else {
      _spin.repeat();
      _pop.forward();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _pop.dispose();
    super.dispose();
  }

  String get _thing => switch (widget.slot) {
        HallSlot.outfit => 'لباس ${widget.item.name}',
        HallSlot.hair => 'موی ${widget.item.name}',
        HallSlot.tattoo => 'تتوی ${widget.item.name}',
        _ => widget.item.name,
      };

  @override
  Widget build(BuildContext context) {
    final pop = CurvedAnimation(parent: _pop, curve: Curves.elasticOut);
    final rise = CurvedAnimation(parent: _pop, curve: const Interval(.25, 1, curve: Curves.easeOutCubic));
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: _night,
        child: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final art = math.min(250.0, box.maxHeight * .32);
            return Stack(
              children: [
                // Light turning behind Mochi.
                Positioned(
                  top: 70 + art / 2 - box.maxWidth,
                  left: 0,
                  right: 0,
                  height: box.maxWidth * 2,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _spin,
                      builder: (_, __) => CustomPaint(painter: _Rays(_spin.value * 2 * math.pi)),
                    ),
                  ),
                ),
                Column(
                  children: [
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(color: _gold.withAlpha(40), borderRadius: BorderRadius.circular(100)),
                      child: const ReText('یه چیز تازه باز شد', fontSize: 12.5, fontWeight: 900, color: _gold),
                    ),
                    const SizedBox(height: 22),
                    ScaleTransition(
                      scale: pop,
                      child: Container(
                        key: const ValueKey('unlock-art'),
                        width: art,
                        height: art,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(center: Alignment(0, -.2), colors: [Color(0xFFFFF4D6), Color(0xFFFFC566)]),
                          boxShadow: [
                            BoxShadow(color: const Color(0xFFFFE7B0).withAlpha(60), spreadRadius: 10),
                            BoxShadow(color: const Color(0xFFFFC566).withAlpha(110), blurRadius: 60, spreadRadius: 10),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        padding: EdgeInsets.all(art * .14),
                        child: HallItemPicture(slot: widget.slot, item: widget.item, hairColor: widget.look.hairColor),
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeTransition(
                      opacity: rise,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(rise),
                        child: Column(children: [
                          // «لباس دکتر» already says what it is.
                          if (_thing == widget.item.name) ...[
                            ReText(widget.slot.label, fontSize: 13, fontWeight: 800, color: _muted),
                            const SizedBox(height: 2),
                          ],
                          ReText(_thing,
                              key: const ValueKey('unlock-title'),
                              fontSize: 30,
                              fontWeight: 1000,
                              color: Colors.white,
                              maxLines: 2,
                              textAlign: TextAlign.center),
                          const SizedBox(height: 4),
                          ReText('با ${widget.item.hours} ساعت درس باز شد', fontSize: 13.5, fontWeight: 800, color: _gold),
                          if (widget.others > 0) ...[
                            const SizedBox(height: 4),
                            ReText('${widget.others} چیز دیگه هم توی کمدت باز شد',
                                key: const ValueKey('unlock-others'), fontSize: 12.5, fontWeight: 700, color: _muted),
                          ],
                        ]),
                      ),
                    ),
                    if (widget.next != null) ...[
                      const SizedBox(height: 26),
                      FadeTransition(opacity: rise, child: _nextCard(widget.next!)),
                    ],
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
                      child: Column(children: [
                        _button('بپوشش', key: const ValueKey('unlock-wear'), main: true, onTap: () => Navigator.of(context).pop(true)),
                        const SizedBox(height: 10),
                        _button('بعداً', key: const ValueKey('unlock-later'), main: false, onTap: () => Navigator.of(context).pop(false)),
                      ]),
                    ),
                  ],
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _nextCard(({HallSlot slot, HallItem item}) next) {
    final need = next.item.hours * 3600;
    // The whole way there, so the bar is never empty right after an unlock.
    final progress = (widget.totalSeconds / need).clamp(0.0, 1.0);
    final left = ((need - widget.totalSeconds) / 3600).ceil();
    return Container(
      key: const ValueKey('unlock-next'),
      margin: const EdgeInsets.symmetric(horizontal: 22),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: Colors.white.withAlpha(16), borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: const Color(0xFFFFE7B0), borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.all(6),
          child: HallItemPicture(
            slot: next.slot,
            item: next.item,
            hairColor: widget.look.hairColor,
            filter: const ColorFilter.matrix([
              .33, .33, .33, 0, -20, //
              .33, .33, .33, 0, -20,
              .33, .33, .33, 0, -20,
              0, 0, 0, 1, 0,
            ]),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ReText('بعدی: ${next.item.name}', fontSize: 13, fontWeight: 900, color: Colors.white, maxLines: 1, textAlign: TextAlign.right),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 6,
                child: Stack(children: [
                  Container(color: Colors.white.withAlpha(30)),
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: progress,
                    child: Container(
                      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFF9A6B), AppColors.primary])),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 5),
            ReText('$left ساعت دیگه', fontSize: 11, fontWeight: 800, color: _muted, textAlign: TextAlign.right),
          ]),
        ),
      ]),
    );
  }
}

Widget _button(String label, {required Key key, required bool main, required VoidCallback onTap}) => SizedBox(
      height: 52,
      width: double.infinity,
      child: FilledButton(
        key: key,
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: main ? AppColors.primary : Colors.white.withAlpha(22),
          shape: const StadiumBorder(),
        ),
        child: ReText(label, fontSize: 15, fontWeight: 1000, color: Colors.white),
      ),
    );

/// Soft gold rays around the centre, fading out.
class _Rays extends CustomPainter {
  _Rays(this.turn);
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0xFFFFC566).withAlpha(70), const Color(0xFFFFC566).withAlpha(0)],
        stops: const [.15, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    const n = 16;
    for (var i = 0; i < n; i++) {
      final a = turn + i * 2 * math.pi / n;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - .09), c.dy + r * math.sin(a - .09))
        ..lineTo(c.dx + r * math.cos(a + .09), c.dy + r * math.sin(a + .09))
        ..close();
      canvas.drawPath(path, paint);
    }
    canvas.drawCircle(
      c,
      r * .45,
      Paint()
        ..shader = RadialGradient(colors: [const Color(0xFFFFC566).withAlpha(90), const Color(0x00FFC566)])
            .createShader(Rect.fromCircle(center: c, radius: r * .45)),
    );
  }

  @override
  bool shouldRepaint(_Rays old) => old.turn != turn;
}
