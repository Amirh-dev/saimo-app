import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simo_learn/presentation/screens/notes/night_cover.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/utils/colors.dart';

/// The ready-made pastel covers a student picks for a note they write. Each is
/// a pastel fill with a light pattern and a paper label carrying the subject
/// and title, like a school notebook. Stored as `preset:<key>`. In dark mode
/// each turns into a [NightScene] of its own colour.
enum PastelDesign {
  dots('خال‌خالی', ThemeColor(0xFFFFD9E3, 0xFF3D2640), ThemeColor(0xFFD6457A, 0xFFE58AAB)),
  grid('شطرنجی', ThemeColor(0xFFD6E6FF, 0xFF213155), ThemeColor(0xFF3F6FD8, 0xFF88A6E7)),
  sun('آفتابی', ThemeColor(0xFFFFF1B8, 0xFF4F3F36), ThemeColor(0xFFB07F00, 0xFFF4D27B)),
  waves('موج', ThemeColor(0xFFD2F3E3, 0xFF224549), ThemeColor(0xFF1C9A62, 0xFF86E9BD)),
  stars('ستاره', ThemeColor(0xFFE6DCFF, 0xFF292654), ThemeColor(0xFF7A55D6, 0xFFB9A2F2)),
  blobs('حباب', ThemeColor(0xFFFFE0CC, 0xFF3F3239), ThemeColor(0xFFD0662A, 0xFFF0A274)),
  stripe('راه‌راه', ThemeColor(0xFFFFD9E3, 0xFF3D2640), ThemeColor(0xFFD6457A, 0xFFE58AAB)),
  ruled('دفتر خط‌دار', ThemeColor(0xFFD6E6FF, 0xFF213155), ThemeColor(0xFF3F6FD8, 0xFF88A6E7)),
  check('چهارخونه', ThemeColor(0xFFD2F3E3, 0xFF224549), ThemeColor(0xFF1C9A62, 0xFF86E9BD)),
  moon('ماه و شب', ThemeColor(0xFFE6DCFF, 0xFF292654), ThemeColor(0xFF7A55D6, 0xFFB9A2F2));

  const PastelDesign(this.label, this.fill, this.ink);

  final String label;
  final Color fill;
  final Color ink;

  String get preset => 'preset:$name';

  /// The design stored in [cover], or one picked from [seed] so a note
  /// without a cover still gets a steady, pretty one.
  static PastelDesign of(String? cover, {String seed = ''}) {
    if (cover != null && cover.startsWith('preset:')) {
      final key = cover.substring(7);
      for (final d in values) {
        if (d.name == key) return d;
      }
    }
    var h = 0;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return values[h % values.length];
  }
}

/// The night scene of [design] for a note or binder named [seed].
NightScene nightScene(PastelDesign design, String seed) => NightScene.of(design.index, seed);

/// A note cover: a picture when [url] is a real image, else a pastel design.
class BookCover extends StatelessWidget {
  const BookCover({super.key, this.cover, required this.title, this.subject = '', this.width = 96, this.showLabel = true, this.seed});

  /// An image URL, a `preset:` key, or null.
  final String? cover;
  final String title;
  final String subject;
  final double width;
  final bool showLabel;

  /// Picks the night scene; [title] when null (give it where [title] is empty).
  final String? seed;

  bool get _isImage => cover != null && !cover!.startsWith('preset:');

  @override
  Widget build(BuildContext context) {
    final height = width * 4 / 3;
    final r = BorderRadius.only(
      topLeft: Radius.circular(width * 0.06),
      bottomLeft: Radius.circular(width * 0.06),
      topRight: Radius.circular(width * 0.16),
      bottomRight: Radius.circular(width * 0.16),
    );
    final design = PastelDesign.of(cover, seed: title);
    Widget face = _isImage
        ? NetImage(cover!, fit: BoxFit.cover, width: width, height: height, errorBuilder: (_, __, ___) => _pastel(design, height))
        : _pastel(design, height);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(borderRadius: r, boxShadow: [
        if (ThemeColor.isDark && !_isImage)
          // The cover's own colour glows a little on the dark shelf.
          BoxShadow(color: nightScene(design, seed ?? title).sky[1].withValues(alpha: 0.5), blurRadius: width * 0.2, offset: Offset(0, width * 0.07), spreadRadius: -width * 0.04)
        else
          const BoxShadow(color: Color(0x222B2A33), blurRadius: 18, offset: Offset(0, 8)),
      ]),
      child: ClipRRect(
        borderRadius: r,
        child: Stack(fit: StackFit.expand, children: [
          face,
          // The spine and the page edge.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: width * 0.07,
            child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0x1F2B2A33), Color(0x052B2A33)]))),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: width * 0.05,
            child: const DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, colors: [Color(0x242B2A33), Color(0x002B2A33)]))),
          ),
        ]),
      ),
    );
  }

  Widget _pastel(PastelDesign d, double height) {
    final night = ThemeColor.isDark ? nightScene(d, seed ?? title) : null;
    return Container(
      color: d.fill,
      child: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: night == null ? _PatternPainter(d) : NightCoverPainter(night))),
        if (showLabel && width >= 64)
          Center(
            child: Container(
              width: width * 0.78,
              padding: EdgeInsets.symmetric(horizontal: width * 0.06, vertical: width * 0.07),
              decoration: BoxDecoration(
                color: const ThemeColor(0xFFFFFDF8, 0xFFFFF9EE),
                borderRadius: BorderRadius.circular(width * 0.1),
                boxShadow: const [BoxShadow(color: Color(0x122B2A33), offset: Offset(0, 3))],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (subject.isNotEmpty) NText(subject, size: width * 0.095, weight: 800, color: night?.ink ?? d.ink, align: TextAlign.center, maxLines: 1),
                NText(title, size: width * 0.13, weight: 1000, color: const Color(0xFF2B2A33), align: TextAlign.center, maxLines: 2, height: 1.45),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _PatternPainter extends CustomPainter {
  _PatternPainter(this.d);

  final PastelDesign d;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = w / 7; // patterns scale with the cover
    final ink = Paint()..color = d.ink.withValues(alpha: 0.2);
    final line = Paint()
      ..color = d.ink.withValues(alpha: 0.16)
      ..strokeWidth = math.max(1, w / 110)
      ..style = PaintingStyle.stroke;
    switch (d) {
      case PastelDesign.dots:
        for (var y = unit / 2; y < h; y += unit) {
          for (var x = unit / 2; x < w; x += unit) {
            canvas.drawCircle(Offset(x, y), unit * 0.14, ink);
          }
        }
      case PastelDesign.grid:
        for (var y = 0.0; y < h; y += unit * 0.9) {
          canvas.drawLine(Offset(0, y), Offset(w, y), line);
        }
        for (var x = 0.0; x < w; x += unit * 0.9) {
          canvas.drawLine(Offset(x, 0), Offset(x, h), line);
        }
      case PastelDesign.sun:
        final c = Offset(w * 0.85, h * 0.08);
        final ray = Paint()..color = d.ink.withValues(alpha: 0.09);
        for (var a = 0.0; a < 2 * math.pi; a += math.pi / 11.25) {
          final path = Path()
            ..moveTo(c.dx, c.dy)
            ..lineTo(c.dx + math.cos(a) * h * 2, c.dy + math.sin(a) * h * 2)
            ..lineTo(c.dx + math.cos(a + math.pi / 22.5) * h * 2, c.dy + math.sin(a + math.pi / 22.5) * h * 2)
            ..close();
          canvas.drawPath(path, ray);
        }
      case PastelDesign.waves:
        final p = Paint()
          ..color = d.ink.withValues(alpha: 0.25)
          ..strokeWidth = math.max(1.2, w / 80)
          ..style = PaintingStyle.stroke;
        for (var y = unit * 0.6; y < h; y += unit * 0.95) {
          final path = Path()..moveTo(0, y);
          for (var x = 0.0; x < w; x += unit * 2) {
            path.quadraticBezierTo(x + unit * 0.5, y - unit * 0.32, x + unit, y);
            path.quadraticBezierTo(x + unit * 1.5, y + unit * 0.32, x + unit * 2, y);
          }
          canvas.drawPath(path, p);
        }
      case PastelDesign.stars:
        final p = Paint()..color = d.ink.withValues(alpha: 0.28);
        var row = 0;
        for (var y = unit * 0.8; y < h; y += unit * 2) {
          for (var x = (row.isOdd ? unit * 1.6 : unit * 0.6); x < w; x += unit * 2.2) {
            _sparkle(canvas, Offset(x, y), unit * 0.42, p);
            canvas.drawCircle(Offset(x + unit * 1.1, y + unit * 1.0), unit * 0.1, p);
          }
          row++;
        }
      case PastelDesign.blobs:
        final p = Paint()..color = const Color(0xFFFFC4A3);
        canvas.drawCircle(Offset(w * 0.18, h * 0.22), w * 0.26, p);
        canvas.drawCircle(Offset(w * 0.88, h * 0.70), w * 0.34, p..color = const Color(0xFFFFC9AB));
        canvas.drawCircle(Offset(w * 0.30, h * 0.92), w * 0.2, p..color = const ThemeColor(0xFFFFD3BA, 0xFF433339));
      case PastelDesign.stripe:
        final p = Paint()
          ..color = d.ink.withValues(alpha: 0.12)
          ..strokeWidth = unit * 0.5;
        for (var x = -h; x < w + h; x += unit * 1.2) {
          canvas.drawLine(Offset(x, 0), Offset(x + h, h), p);
        }
      case PastelDesign.ruled:
        for (var y = unit * 0.8; y < h; y += unit * 0.75) {
          canvas.drawLine(Offset(0, y), Offset(w, y), line);
        }
        canvas.drawLine(
            Offset(w * 0.18, 0),
            Offset(w * 0.18, h),
            Paint()
              ..color = d.ink.withValues(alpha: 0.3)
              ..strokeWidth = math.max(1.2, w / 70));
      case PastelDesign.check:
        final p = Paint()..color = d.ink.withValues(alpha: 0.1);
        final s = unit * 0.7;
        for (var y = 0; y * s < h; y++) {
          for (var x = 0; x * s < w; x++) {
            if ((x + y).isEven) canvas.drawRect(Rect.fromLTWH(x * s, y * s, s, s), p);
          }
        }
      case PastelDesign.moon:
        final star = Paint()..color = d.ink.withValues(alpha: 0.35);
        for (var y = unit * 0.5; y < h; y += unit * 1.3) {
          for (var x = unit * 0.4; x < w; x += unit * 1.7) {
            canvas.drawCircle(Offset(x + (y % 3), y), unit * 0.09, star);
          }
        }
        final c = Offset(w * 0.78, h * 0.18);
        canvas.drawCircle(c, w * 0.15, Paint()..color = const ThemeColor(0xFFFFF8D6, 0xFF493C36));
        canvas.drawCircle(c.translate(-w * 0.05, -w * 0.04), w * 0.13, Paint()..color = d.fill);
    }
  }

  void _sparkle(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 0.15, c.dy - r * 0.15, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + r * 0.15, c.dy + r * 0.15, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - r * 0.15, c.dy + r * 0.15, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - r * 0.15, c.dy - r * 0.15, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.d != d;
}
