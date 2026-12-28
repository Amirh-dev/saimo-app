import 'package:flutter/material.dart';
import 'package:simo_learn/presentation/screens/notes/night_cover.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:simo_learn/utils/colors.dart';

/// The ready-made covers of notes and binders, stored as `preset:<key>`. Each
/// is a colour family drawn as one of its [NightScene]s, by day and by night,
/// with a paper label carrying the subject and title.
enum PastelDesign {
  dots('خال‌خالی'),
  grid('شطرنجی'),
  sun('آفتابی'),
  waves('موج'),
  stars('ستاره'),
  blobs('حباب'),
  stripe('راه‌راه'),
  ruled('دفتر خط‌دار'),
  check('چهارخونه'),
  moon('ماه و شب');

  const PastelDesign(this.label);

  final String label;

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

/// The scene of [design] for a note or binder named [seed].
NightScene nightScene(PastelDesign design, String seed) => NightScene.of(design.index, seed);

/// A note cover: a picture when [url] is a real image, else a drawn scene.
class BookCover extends StatelessWidget {
  const BookCover({super.key, this.cover, required this.title, this.subject = '', this.width = 96, this.showLabel = true, this.seed});

  /// An image URL, a `preset:` key, or null.
  final String? cover;
  final String title;
  final String subject;
  final double width;
  final bool showLabel;

  /// Picks the scene; [title] when null (give it where [title] is empty).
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
        if (!_isImage)
          // The cover's own colour glows a little on the shelf.
          BoxShadow(color: nightScene(design, seed ?? title).sky[1].withValues(alpha: ThemeColor.isDark ? 0.5 : 0.35), blurRadius: width * 0.2, offset: Offset(0, width * 0.07), spreadRadius: -width * 0.04)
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
    final scene = nightScene(d, seed ?? title);
    return Container(
      color: scene.sky[1],
      child: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: NightCoverPainter(scene))),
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
                if (subject.isNotEmpty) NText(subject, size: width * 0.095, weight: 800, color: scene.ink, align: TextAlign.center, maxLines: 1),
                NText(title, size: width * 0.13, weight: 1000, color: const Color(0xFF2B2A33), align: TextAlign.center, maxLines: 2, height: 1.45),
              ]),
            ),
          ),
      ]),
    );
  }
}
