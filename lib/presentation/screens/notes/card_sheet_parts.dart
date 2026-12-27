import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:simo_learn/utils/_utils.dart';

// Pieces shared by the two card sheets: «کارت تازه» (a card without a note)
// and «از این بلاک کارت بساز» (a card from a note block), so both look and
// work the same.

/// A right-to-left mark: around a numbered blank it keeps the blank in its
/// place beside Latin words.
final rlm = String.fromCharCode(0x200F);

/// A word on a chip; a formula is drawn as one.
Widget wordText(String w, {required bool picked}) {
  final color = picked ? AppColors.primary : AppColors.black1;
  if (MathText.hasMath(w)) return MathText(w, style: Kit.style(size: 14, weight: picked ? 900 : 700, color: color, height: 1.5), textAlign: TextAlign.center);
  return NText(w, size: 14, weight: picked ? 900 : 700, color: color, maxLines: 1);
}

/// The kinds of card to choose from: a gray capsule, the chosen one dark.
class CardKindBar extends StatelessWidget {
  const CardKindBar({super.key, required this.items, required this.index, required this.onChanged});
  final List<({IconData? icon, Widget Function(Color color) label, String name})> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
        child: Row(children: [
          for (final (i, k) in items.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                label: k.name,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 40,
                    decoration: BoxDecoration(color: i == index ? AppColors.inverse : Colors.transparent, borderRadius: BorderRadius.circular(100)),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: IconTheme(
                          data: IconThemeData(size: 16, color: i == index ? Colors.white : AppColors.gray),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (k.icon != null) ...[Icon(k.icon), const SizedBox(width: 5)],
                            k.label(i == index ? Colors.white : AppColors.gray),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}

class CardWord extends StatelessWidget {
  const CardWord({super.key, required this.text, required this.picked, required this.onTap});
  final String text;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: picked,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: picked ? const ThemeColor(0xFFFFE9DF, 0xFF3B2E39) : AppColors.whiteSec,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: picked ? AppColors.primary : const ThemeColor(0xFFDADDE3, 0xFF2A3152), width: picked ? 1.8 : 1),
            ),
            child: wordText(text, picked: picked),
          ),
        ),
      );
}

/// The picture with its places covered (or, flipped, shown with a frame).
class MaskedPicture extends StatelessWidget {
  const MaskedPicture({super.key, required this.url, required this.masks, required this.open, this.numbered = false});
  final String url;
  final List<ReviewMask> masks;
  final bool open;
  final bool numbered;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(children: [
          NetImage(url, fit: BoxFit.contain),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, c) => Stack(children: [
                for (final (i, m) in masks.indexed)
                  Positioned(
                    left: m.x / 100 * c.maxWidth,
                    top: m.y / 100 * c.maxHeight,
                    width: m.w / 100 * c.maxWidth,
                    height: m.h / 100 * c.maxHeight,
                    child: Container(
                      decoration: BoxDecoration(
                        color: open ? Colors.transparent : AppColors.primary,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.primary, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: numbered && !open ? FittedBox(child: NText(faNum(i + 1), size: 10, weight: 1000, color: Colors.white, maxLines: 1)) : null,
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      );
}

/// «کارت قبلی» / «کارت بعدی» in the preview, when it shows several cards.
class CardPageArrow extends StatelessWidget {
  const CardPageArrow({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        enabled: onTap != null,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap ?? () {}, // a disabled arrow still mustn't flip the card
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 34,
            height: 30,
            alignment: Alignment.center,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: onTap == null ? AppColors.gray1 : AppColors.inverse, shape: BoxShape.circle),
              child: Icon(icon, size: 18, color: onTap == null ? AppColors.gray2 : Colors.white),
            ),
          ),
        ),
      );
}

/// Picked neighbouring words as one orange piece, each word still tappable;
/// [number] is its card when there are several.
class CardWordGroup extends StatelessWidget {
  const CardWordGroup({super.key, required this.words, required this.number, required this.onTap});
  final List<String> words;
  final int? number;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
          decoration: BoxDecoration(
            color: const ThemeColor(0xFFFFE9DF, 0xFF3B2E39),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.primary, width: 1.8),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final (k, w) in words.indexed) ...[
              if (k > 0) Container(width: 1, height: 16, color: const Color(0x55F04E23)),
              Semantics(
                button: true,
                selected: true,
                child: GestureDetector(
                  onTap: () => onTap(k),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                    child: wordText(w, picked: true),
                  ),
                ),
              ),
            ],
          ]),
        ),
        if (number != null)
          PositionedDirectional(
            top: -8,
            start: -8,
            child: Container(
              width: 19,
              height: 19,
              decoration: BoxDecoration(color: AppColors.inverse, shape: BoxShape.circle, border: Border.all(color: AppColors.whiteSec, width: 2)),
              child: Center(child: NText(faNum(number!), size: 9.5, weight: 1000, color: Colors.white, maxLines: 1)),
            ),
          ),
      ]);
}

class SheetHint extends StatelessWidget {
  const SheetHint(this.text, {super.key, required this.icon});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
        child: Row(children: [
          Icon(icon, size: 15, color: AppColors.gray),
          const SizedBox(width: 5),
          Expanded(child: NText(text, size: 11.5, weight: 700, color: AppColors.gray, maxLines: 2)),
        ]),
      );
}

/// The preview with [behind] more cards peeking out under it.
class CardStack extends StatelessWidget {
  const CardStack({super.key, required this.behind, required this.height, required this.child});
  final int behind;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (behind == 0) return child;
    return SizedBox(
      height: height + 14.0 * behind,
      child: Stack(children: [
        for (var i = behind; i > 0; i--)
          Positioned(
            top: 14.0 * i,
            left: 12.0 * i,
            right: 0,
            child: Transform.rotate(
              angle: 0.04 * i,
              child: Container(
                height: height,
                decoration: BoxDecoration(
                  color: AppColors.whiteSec,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const ThemeColor(0xFFD6E4FF, 0xFF273E73), width: 3),
                ),
              ),
            ),
          ),
        Positioned(top: 0, left: 0, right: 12.0 * behind, child: child),
      ]),
    );
  }
}
