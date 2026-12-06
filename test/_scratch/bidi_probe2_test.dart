import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('selection boxes of placeholders follow logical order', () {
    String c(int x) => String.fromCharCode(x);
    final span = TextSpan(style: const TextStyle(fontSize: 14), children: [
      const TextSpan(text: 'ارتفاع '),
      TextSpan(text: c(0x2066)), const WidgetSpan(child: SizedBox()), TextSpan(text: c(0x200b)), const WidgetSpan(child: SizedBox()), TextSpan(text: c(0x2069)),
      const TextSpan(text: ' و '),
      TextSpan(text: c(0x2066)), const WidgetSpan(child: SizedBox()), TextSpan(text: c(0x2069)),
      const TextSpan(text: ' تا آخر خط و باز هم متن فارسی طولانی برای شکستن خط '),
      TextSpan(text: c(0x2066)), const WidgetSpan(child: SizedBox()), TextSpan(text: c(0x200b)), const WidgetSpan(child: SizedBox()), TextSpan(text: c(0x2069)),
      const TextSpan(text: '.'),
    ]);
    final tp = TextPainter(text: span, textDirection: TextDirection.rtl);
    tp.setPlaceholderDimensions([for (var i = 0; i < 5; i++) PlaceholderDimensions(size: Size(20.0 + 10 * i, 12), alignment: ui.PlaceholderAlignment.middle)]);
    tp.layout(maxWidth: 300);
    final plain = span.toPlainText(includePlaceholders: true);
    final offs = [for (var i = 0; i < plain.length; i++) if (plain.codeUnitAt(i) == 0xFFFC) i];
    for (final o in offs) {
      final b = tp.getBoxesForSelection(TextSelection(baseOffset: o, extentOffset: o + 1));
      final c0 = tp.getOffsetForCaret(TextPosition(offset: o), Rect.zero);
      final c1 = tp.getOffsetForCaret(TextPosition(offset: o + 1, affinity: TextAffinity.upstream), Rect.zero);
      // ignore: avoid_print
      print('caret $o: ${c0.dx.round()},${c0.dy.round()} -> ${c1.dx.round()},${c1.dy.round()}');
      // ignore: avoid_print
      print('offset $o: ${b.map((x) => '${x.left.round()},${x.top.round()}').toList()}');
    }
    for (final w in ['ارتفاع', ' و ', ' تا ']) {
      final i = plain.indexOf(w);
      final b = tp.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + w.length));
      // ignore: avoid_print
      print('$w @$i: ${b.map((x) => '${x.left.round()}-${x.right.round()},${x.top.round()}').toList()}');
    }
    // ignore: avoid_print
    print('inline: ${tp.inlinePlaceholderBoxes!.map((x) => '${x.left.round()}-${x.right.round()},${x.top.round()}').toList()}');
  });
}
