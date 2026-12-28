import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// Shared pieces of the notes screens, in the app's look: white cards on the
/// grey background, pills, soft long shadows, dark selections and one orange
/// action per screen.

const notesShadow = [BoxShadow(color: Color(0x0A000000), blurRadius: 24, offset: Offset(0, 10))];
const notesSoftShadow = [BoxShadow(color: Color(0x0A000000), blurRadius: 15, offset: Offset(0, 8))];

const kWrongInk = ThemeColor(0xFFC41A1A, 0xFFEE8181);
const kWrongSoft = ThemeColor(0xFFFDECEC, 0xFF392639);

/// Behind a white tick.
const kRightFill = ThemeColor(0xFF0F8A48, 0xFF17A05A);

const kRightInk = ThemeColor(0xFF0F8A48, 0xFF7EF1B3);
const kRightSoft = ThemeColor(0xFFE8F6EE, 0xFF214044);
const kBlueSoft = ThemeColor(0xFFEEF1FD, 0xFF212B51);
const kBlueInk = ThemeColor(0xFF2F49C9, 0xFF8B9AE4);
const kAmberSoft = ThemeColor(0xFFFFF6DF, 0xFF473B36);

/// Right-aligned, wrapping text (ReText cuts to one line by default).
class NText extends StatelessWidget {
  const NText(
    this.text, {
    super.key,
    this.size = 13,
    this.weight = 600,
    this.color = AppColors.black1,
    this.align = TextAlign.right,
    this.maxLines,
    this.height,
  });

  final String text;
  final double size;
  final Object weight;
  final Color color;
  final TextAlign align;
  final int? maxLines;
  final double? height;

  @override
  Widget build(BuildContext context) {
    // Note content may hold $…$ formulas; those are typeset like the book.
    if (MathText.hasMath(text)) {
      return MathText(
        text,
        style: TextStyle(
          fontSize: size,
          height: height,
          color: color,
          letterSpacing: -0.5,
          fontFamily: AppFonts.iranSansVar,
          fontVariations: AppFonts.fontVariations(weight),
        ),
        textAlign: align,
        maxLines: maxLines,
        overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
      );
    }
    return ReText(
      text,
      fontSize: size,
      fontWeight: weight,
      color: color,
      textAlign: align,
      maxLines: maxLines,
      lineHeight: height,
      overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
    );
  }
}

String faNum(num n) => toPersianNumber(n.toString(), separated: true);

/// The price before the discount, crossed out, and the percent off.
class DiscountLine extends StatelessWidget {
  const DiscountLine({super.key, required this.note, this.color = AppColors.gray, this.size = 12, this.short = false});
  final StoreNote note;

  /// Only the percent, without the word «تخفیف», for narrow tiles.
  final bool short;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final percent = note.discountPercent;
    return Semantics(
      label: 'قیمت پیش از تخفیف ${faNum(note.listPriceToman)} تومان${percent > 0 ? '، ${faNum(percent)} درصد تخفیف' : ''}',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(
          faNum(note.listPriceToman),
          maxLines: 1,
          style: TextStyle(
            fontSize: size,
            letterSpacing: -0.5,
            fontFamily: AppFonts.iranSansVar,
            fontVariations: AppFonts.fontVariations(600),
            color: color,
            decoration: TextDecoration.lineThrough,
            decorationColor: color,
          ),
        ),
        if (percent > 0) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(color: kRightSoft, borderRadius: BorderRadius.circular(100)),
            child: NText(short ? '${faNum(percent)}٪' : '${faNum(percent)}٪ تخفیف', size: size - 1, weight: 900, color: kRightInk, maxLines: 1),
          ),
        ],
      ]),
    );
  }
}

String priceLabel(int toman) => toman == 0 ? 'رایگان' : '${faNum(toman)} تومان';

/// "۳ دقیقه", "۲ روز"… for the review buttons.
/// When a card comes back, said the way a student says it: «فردا», «۴ روز دیگه».
String dueLabel(int seconds) {
  final days = (seconds / 86400).ceil();
  if (days <= 1) return 'فردا';
  if (days == 2) return 'پس‌فردا';
  return '${waitLabel(seconds)} دیگر';
}

/// The Leitner box icon: a plain box with a lid, used wherever the box is.
class BoxIcon extends StatelessWidget {
  const BoxIcon({super.key, this.size = 24, this.color});

  final double size;
  final Color? color;

  static const _svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.9" '
      'stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="5" rx="1.6"/>'
      '<path d="M5 9v9.5A2.5 2.5 0 007.5 21h9a2.5 2.5 0 002.5-2.5V9"/><path d="M10 13h4"/></svg>';

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? AppColors.black1;
    return SvgPicture.string(_svg, width: size, height: size, colorFilter: ColorFilter.mode(c, BlendMode.srcIn));
  }
}

String waitLabel(int seconds) {
  if (seconds < 60) return 'الان';
  if (seconds < 3600) return '${faNum((seconds / 60).round())} دقیقه';
  if (seconds < 86400) return '${faNum((seconds / 3600).round())} ساعت';
  final days = (seconds / 86400).round();
  if (days < 30) return '${faNum(days)} روز';
  if (days < 365) return '${faNum((days / 30).round())} ماه';
  return '${faNum((days / 365).round())} سال';
}

String gradeLabel(int grade) => switch (grade) {
      10 => 'دهم',
      11 => 'یازدهم',
      12 => 'دوازدهم',
      _ => '',
    };

/// A note's cover, or a calm placeholder with the subject's first letter.
class NoteCover extends StatelessWidget {
  const NoteCover({super.key, required this.url, required this.subject, this.width = 64, this.height = 80, this.radius = 16});

  final String? url;
  final String subject;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppColors.gray1,
      alignment: Alignment.center,
      child: Icon(SolarIconsOutline.notebook, color: AppColors.gray, size: width * 0.36),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: url == null ? placeholder : NetImage(url!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => placeholder),
      ),
    );
  }
}

/// A network image that may be an SVG (note diagrams usually are).
class NoteImage extends StatelessWidget {
  const NoteImage(this.url, {super.key, this.height, this.fitWidth = false, this.overlay});

  final String url;
  final double? height;

  /// Full width at the picture's own aspect ratio, with nothing around it, so
  /// things laid over it (occlusion masks) line up with the picture.
  final bool fitWidth;

  /// Laid over a [fitWidth] picture, and only once the picture shows: masks
  /// over a picture that is loading or missing would hide nothing.
  final Widget? overlay;

  Widget _covered(Widget picture) => overlay == null ? picture : Stack(children: [picture, Positioned.fill(child: overlay!)]);

  @override
  Widget build(BuildContext context) {
    final isSvg = Uri.tryParse(url)?.path.toLowerCase().endsWith('.svg') ?? false;
    if (fitWidth) {
      return LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        Widget waiting({bool failed = false}) => Container(
              width: w,
              height: w * 0.6,
              color: AppColors.gray1,
              alignment: Alignment.center,
              child: failed ? const NText('عکس باز نشد. اینترنتت وصله؟', size: 13, weight: 700, color: AppColors.gray) : null,
            );
        return isSvg
            ? FutureBuilder<String>(
                future: _svgText(url),
                builder: (context, snap) => snap.hasData ? _covered(SvgPicture.string(snap.data!, width: w, fit: BoxFit.fitWidth)) : waiting(failed: snap.hasError),
              )
            : NetImage(
                url,
                width: w,
                fit: BoxFit.fitWidth,
                frameBuilder: (_, child, frame, __) => frame == null ? waiting() : _covered(child),
                errorBuilder: (_, __, ___) => waiting(failed: true),
              );
      });
    }
    final child = isSvg
        ? FutureBuilder<String>(
            future: _svgText(url),
            builder: (context, snap) => snap.hasData ? SvgPicture.string(snap.data!, height: height, fit: BoxFit.contain) : SizedBox(height: height ?? 120),
          )
        : NetImage(url, height: height, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink());
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(color: AppColors.gray1, child: Center(child: child)),
    );
  }
}

// Diagrams name a CSS font stack; Flutter needs one family it knows, or
// Persian labels come out blank. Cached so rebuilds don't refetch.
final _svgCache = <String, Future<String>>{};

Future<String> _svgText(String url) => _svgCache.putIfAbsent(url, () async {
      final res = await http.get(Uri.parse(url));
      if (res.statusCode != 200) throw Exception('svg ${res.statusCode}');
      return utf8
          .decode(res.bodyBytes)
          .replaceAll(RegExp(r'font-family="[^"]*"'), 'font-family="${AppFonts.iranSansVar}"')
          .replaceAll(RegExp(r'''font-family:\s*[^;'"]+'''), 'font-family: ${AppFonts.iranSansVar}');
    });

class NPill extends StatelessWidget {
  const NPill(this.label, {super.key, this.background = AppColors.gray1, this.color = AppColors.black1, this.icon});

  final String label;
  final Color background;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(100)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.rtl,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
          Flexible(child: NText(label, size: 11.5, weight: 800, color: color, maxLines: 1)),
        ],
      ),
    );
  }
}

/// A white rounded card.
class NCard extends StatelessWidget {
  const NCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.radius = 24, this.color = AppColors.whiteSec, this.onTap});

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius), boxShadow: notesShadow),
      child: child,
    );
    if (onTap == null) return box;
    return GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: box);
  }
}

/// A round icon button on a white disc (back, close).
class NRoundButton extends StatelessWidget {
  const NRoundButton({super.key, required this.icon, required this.onTap, required this.label, this.background = AppColors.whiteSec});

  final IconData icon;
  final VoidCallback onTap;
  final String label;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle, boxShadow: notesSoftShadow),
          child: Icon(icon, size: 20, color: AppColors.black1),
        ),
      ),
    );
  }
}

/// The two-option capsule switch (dark selection).
class NSegment extends StatelessWidget {
  const NSegment({super.key, required this.labels, required this.index, required this.onChanged});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(100)),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? AppColors.inverse : Colors.transparent,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: NText(labels[i],
                      size: 14, weight: i == index ? 800 : 600, color: i == index ? Colors.white : AppColors.black1, align: TextAlign.center, maxLines: 1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A centred message with an optional action: empty and error states.
class NMessage extends StatelessWidget {
  const NMessage({super.key, required this.title, this.body, this.action, this.onAction, this.icon = SolarIconsOutline.notebook, this.iconWidget});

  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;
  final IconData icon;
  final Widget? iconWidget;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: AppColors.whiteSec, shape: BoxShape.circle, boxShadow: notesSoftShadow),
            child: Center(child: iconWidget ?? Icon(icon, color: AppColors.black1, size: 28)),
          ),
          const SizedBox(height: 16),
          NText(title, size: 16, weight: 900, align: TextAlign.center),
          if (body != null) ...[
            const SizedBox(height: 6),
            NText(body!, size: 13, color: AppColors.gray, align: TextAlign.center, height: 1.8),
          ],
          if (action != null && onAction != null) ...[
            const SizedBox(height: 18),
            GestureDetector(
              onTap: onAction,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(100)),
                child: NText(action!, size: 14, weight: 800, color: Colors.white, maxLines: 1),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A screen of the notes section: grey page, RTL, safe area.
class NotesPage extends StatelessWidget {
  const NotesPage({super.key, required this.child, this.background = AppColors.gray1, this.bottom});

  final Widget child;
  final Color background;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(bottom: bottom == null, child: child),
      ),
      bottomNavigationBar: bottom == null ? null : Directionality(textDirection: TextDirection.rtl, child: SafeArea(top: false, child: bottom!)),
    );
  }
}

/// A title row: back button on the right, a title, and optional trailing.
class NotesTopBar extends StatelessWidget {
  const NotesTopBar({super.key, required this.title, this.subtitle, this.trailing, this.close = false});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool close;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          NRoundButton(
            icon: close ? Icons.close_rounded : Icons.arrow_back_rounded,
            label: close ? 'بستن' : 'برگشت',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                NText(title, size: 16, weight: 900, maxLines: 1),
                if (subtitle != null) NText(subtitle!, size: 12, weight: 500, color: AppColors.gray, maxLines: 1),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

String errorText(Object error, String fallback) {
  final text = error.toString();
  debugPrint('notes error: $text');
  // Server messages are English for developers; students get the fallback.
  // Debug builds add the real reason under it, so a failure can be traced.
  if (RegExp(r'[؀-ۿ]').hasMatch(text)) return text.replaceFirst('Exception: ', '');
  return kDebugMode ? '$fallback\n$text' : fallback;
}

/// A question's explanation. Written in lines it is a worked solution, laid out
/// like the note pages: the first plain line as «خط فکری», lines «۱) …» as
/// numbered steps (a «label:» before the formula in bold), a «دام تست: …» line
/// in a warning box. A one-line explanation stays plain text.
class NExplanation extends StatelessWidget {
  const NExplanation(this.text, {super.key});

  final String text;

  static final _step = RegExp(r'^\s*[0-9۰-۹]+\)\s*');
  static final _trap = RegExp(r'^\s*دام تست(ی)?\s*:\s*');

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.length < 2) {
      return NText(text, size: 13, weight: 500, color: AppColors.dark9Color, height: 1.9);
    }
    final children = <Widget>[];
    var step = 0;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_step.hasMatch(line)) {
        step++;
        children.add(_Step(n: step, text: line.replaceFirst(_step, '')));
        continue;
      }
      step = 0;
      if (_trap.hasMatch(line)) {
        children.add(_Box(label: 'دام تستی', icon: Icons.warning_amber_rounded, color: const ThemeColor(0xFFFDE3EA, 0xFF3B2640), text: line.replaceFirst(_trap, '')));
      } else if (i == 0) {
        children.add(_Box(label: 'خط فکری', color: kBlueSoft, text: line));
      } else {
        children.add(NText(line, size: 13, weight: 500, color: AppColors.dark9Color, height: 1.9));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final c in children) Padding(padding: const EdgeInsets.only(bottom: 10), child: c)],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.label, required this.color, required this.text, this.icon});

  final String label;
  final IconData? icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(alignment: AlignmentDirectional.centerStart, child: NPill(label, background: AppColors.whiteSec, color: AppColors.black1, icon: icon)),
          const SizedBox(height: 6),
          NText(text, size: 13, weight: 500, color: AppColors.black1, height: 1.9),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.text});

  static const _colors = [ThemeColor(0xFFFFE2D1, 0xFF3E3139), ThemeColor(0xFFDCE6FF, 0xFF212E54), ThemeColor(0xFFD6F3E4, 0xFF224447), ThemeColor(0xFFE9E0FF, 0xFF292653)];

  final int n;
  final String text;

  @override
  Widget build(BuildContext context) {
    final cut = text.indexOf(':');
    final dollar = text.indexOf(r'$');
    final split = cut > 0 && dollar > cut;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      textDirection: TextDirection.rtl,
      children: [
        Container(
          width: 26,
          height: 26,
          margin: const EdgeInsets.only(top: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _colors[(n - 1) % _colors.length],
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.black1, width: 1.3),
          ),
          child: NText(faNum(n), size: 12, weight: 900, align: TextAlign.center),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: split
                ? [
                    NText(text.substring(0, cut + 1), size: 13, weight: 800, color: AppColors.black1, height: 1.9),
                    NText(text.substring(cut + 1).trim(), size: 13, weight: 500, color: AppColors.black1, height: 1.9),
                  ]
                : [NText(text, size: 13, weight: 500, color: AppColors.black1, height: 1.9)],
          ),
        ),
      ],
    );
  }
}
