import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// While the store is being built, every way into it opens [StoreSoonScreen]
/// instead. Set to true to open the real store again.
const bool kStoreOpen = false;

/// «فروشگاه داره آماده می‌شه»: an orange page with floating notes and an
/// exam sheet, telling the student smart notes and exams are on the way.
class StoreSoonScreen extends StatefulWidget {
  const StoreSoonScreen({super.key, this.animate = true});

  /// Off in tests and screenshots, so the page can settle.
  final bool animate;

  @override
  State<StoreSoonScreen> createState() => _StoreSoonScreenState();
}

class _StoreSoonScreenState extends State<StoreSoonScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));

  @override
  void initState() {
    super.initState();
    if (widget.animate) _float.repeat();
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  static const _top = Color(0xFFFF7A3D);
  static const _bottom = AppColors.primary;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bottom,
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_top, _bottom]),
            ),
            child: Stack(children: [
              const Positioned.fill(child: CustomPaint(painter: _GlowPainter())),
              SafeArea(
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    // Left, pointing left, like the store's own back button.
                    child: Directionality(textDirection: TextDirection.ltr, child: Row(children: [
                      _RoundButton(icon: Icons.arrow_back_rounded, label: 'برگشت', onTap: () => Navigator.of(context).maybePop()),
                      const Spacer(),
                    ])),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) => SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: c.maxHeight - 16),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            AnimatedBuilder(animation: _float, builder: (_, __) => _Scene(t: _float.value)),
                            const SizedBox(height: 22),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(99)),
                              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(SolarIconsBold.magicStick, size: 15, color: Colors.white),
                                SizedBox(width: 6),
                                NText('در حال ساخت', size: 12.5, weight: 900, color: Colors.white, maxLines: 1),
                              ]),
                            ),
                            const SizedBox(height: 12),
                            const NText('فروشگاه به‌زودی باز می‌شود', size: 25, weight: 1000, color: Colors.white, align: TextAlign.center, maxLines: 2),
                            const SizedBox(height: 8),
                            const NText(
                              'جزوه‌های هوشمند و آزمون‌های زیادی این‌جا اضافه می‌شود.',
                              size: 14.5,
                              weight: 600,
                              color: Color(0xF2FFFFFF),
                              align: TextAlign.center,
                              height: 1.8,
                            ),
                            const SizedBox(height: 22),
                            const _Coming(icon: SolarIconsBold.notebook, title: 'جزوه‌های هوشمند', sub: 'درسنامه، تست و فلش‌کارت، همه یک‌جا'),
                            const SizedBox(height: 8),
                            const _Coming(icon: SolarIconsBold.clipboardCheck, title: 'آزمون‌های فصل‌به‌فصل', sub: 'جواب بدهید و اشکالتان را پیدا کنید'),
                            const SizedBox(height: 8),
                            const _Coming(icon: SolarIconsBold.layers, title: 'فلش‌کارت‌های آماده', sub: 'مستقیم به جعبهٔ لایتنر شما می‌روند'),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: Material(
                        color: AppColors.whiteSec,
                        borderRadius: BorderRadius.circular(99),
                        elevation: 0,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => Navigator.of(context).maybePop(),
                          child: const Center(child: NText('منتظر می‌مانم', size: 16, weight: 1000, color: AppColors.primary, maxLines: 1)),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Three pastel notes fanned out with an exam sheet in front, bobbing slowly.
class _Scene extends StatelessWidget {
  const _Scene({required this.t});

  final double t;

  double _bob(double phase) => math.sin((t + phase) * 2 * math.pi) * 6;

  @override
  Widget build(BuildContext context) {
    Widget tilt(double angle, Offset at, double phase, Widget child) => Positioned(
          left: at.dx,
          top: at.dy + _bob(phase),
          child: Transform.rotate(angle: angle, child: child),
        );
    return SizedBox(
      width: 280,
      height: 210,
      child: Stack(clipBehavior: Clip.none, children: [
        // Soft white disc behind everything.
        Positioned(
          left: 40,
          top: 5,
          child: Container(width: 200, height: 200, decoration: const BoxDecoration(color: Color(0x26FFFFFF), shape: BoxShape.circle)),
        ),
        tilt(-0.22, const Offset(20, 30), 0.0, const BookCover(cover: 'preset:grid', title: 'فیزیک ۱۲', subject: 'جزوه', width: 92)),
        tilt(0.2, const Offset(170, 26), 0.5, const BookCover(cover: 'preset:waves', title: 'زیست ۱۲', subject: 'جزوه', width: 92)),
        tilt(0.0, const Offset(90, 6), 0.25, const BookCover(cover: 'preset:sun', title: 'ریاضی ۱۲', subject: 'جزوه', width: 100)),
        tilt(-0.06, const Offset(104, 118), 0.75, const _ExamSheet()),
        for (final s in const [(Offset(8, 10), 0.1, 10.0), (Offset(256, 4), 0.6, 13.0), (Offset(250, 160), 0.35, 9.0), (Offset(14, 176), 0.85, 8.0)])
          Positioned(
            left: s.$1.dx,
            top: s.$1.dy + _bob(s.$2) * 0.8,
            child: Opacity(
              opacity: 0.55 + 0.45 * ((math.sin((t + s.$2) * 2 * math.pi) + 1) / 2),
              child: Icon(Icons.auto_awesome_rounded, size: s.$3 * 1.6, color: Colors.white),
            ),
          ),
      ]),
    );
  }
}

/// A small answer sheet: four question rows with one choice ticked.
class _ExamSheet extends StatelessWidget {
  const _ExamSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0x332B2A33), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const NText('آزمون', size: 11, weight: 1000, color: Color(0xFF2B2A33), maxLines: 1),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: const Color(0xFFD2F3E3), borderRadius: BorderRadius.circular(99)),
            child: const NText('۹۰٪', size: 9.5, weight: 900, color: Color(0xFF1C9A62), maxLines: 1),
          ),
        ]),
        const SizedBox(height: 8),
        for (var q = 0; q < 3; q++) ...[
          Row(children: [
            for (var o = 0; o < 4; o++) ...[
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: o == [1, 3, 0][q] ? AppColors.primary : Colors.transparent,
                  border: Border.all(color: o == [1, 3, 0][q] ? AppColors.primary : const Color(0xFFD9D9E0), width: 1.6),
                ),
              ),
              if (o < 3) const SizedBox(width: 8),
            ],
          ]),
          if (q < 2) const SizedBox(height: 7),
        ],
      ]),
    );
  }
}

class _Coming extends StatelessWidget {
  const _Coming({required this.icon, required this.title, required this.sub});

  final IconData icon;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(color: const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(22)),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(color: AppColors.whiteSec, shape: BoxShape.circle),
          child: Icon(icon, size: 22, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NText(title, size: 14.5, weight: 900, color: Colors.white, maxLines: 1),
            const SizedBox(height: 2),
            NText(sub, size: 12, weight: 600, color: const Color(0xD9FFFFFF), maxLines: 1),
          ]),
        ),
      ]),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: const Color(0x33FFFFFF),
        shape: const CircleBorder(),
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox(width: 44, height: 44, child: Icon(icon, color: Colors.white))),
      ),
    );
  }
}

/// Two big soft light spots on the orange.
class _GlowPainter extends CustomPainter {
  const _GlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset c, double r, double a) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: a), Colors.white.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    glow(Offset(size.width * 0.9, size.height * 0.08), size.width * 0.6, 0.18);
    glow(Offset(size.width * 0.05, size.height * 0.62), size.width * 0.5, 0.10);
  }

  @override
  bool shouldRepaint(covariant _GlowPainter oldDelegate) => false;
}
