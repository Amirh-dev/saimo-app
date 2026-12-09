import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';

import '../tasks/support/app_fonts.dart';

/// Persian and English in one field: the caret goes where the eye expects.
void main() {
  setUpAll(loadAppFonts);

  Future<KitTextController> field(WidgetTester tester, String text) async {
    final c = KitTextController(text: text);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: KitBidiTap(
              child: TextField(controller: c, textDirection: TextDirection.rtl, style: Kit.style(size: 20)),
            ),
          ),
        ),
      ),
    ));
    return c;
  }

  Rect fieldRect(WidgetTester tester) => tester.getRect(find.byType(EditableText));

  testWidgets('a tap left of a line that ends in English puts the caret after its last letter', (tester) async {
    final c = await field(tester, 'سلام hello');
    final r = fieldRect(tester);
    await tester.tapAt(Offset(r.left + 6, r.center.dy));
    await tester.pumpAndSettle();
    expect(c.selection.baseOffset, c.text.length);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    expect(c.text, 'سلام hell', reason: 'backspace takes the English letter, not the space');
  });

  testWidgets('a tap right of a line that starts in English puts the caret at its start', (tester) async {
    final c = await field(tester, 'hello سلام');
    final r = fieldRect(tester);
    await tester.tapAt(Offset(r.right - 2, r.center.dy));
    await tester.pumpAndSettle();
    expect(c.selection.baseOffset, 0);
  });

  testWidgets('a tap on the text itself is left alone', (tester) async {
    final c = await field(tester, 'سلام hello دنیا');
    final r = fieldRect(tester);
    await tester.tapAt(Offset(r.right - 40, r.center.dy));
    await tester.pumpAndSettle();
    expect(c.selection.baseOffset, lessThan(5));
  });

  test('typing English, the caret sticks to the letter just typed', () {
    final c = KitTextController();
    c.value = const TextEditingValue(text: 'سلام h', selection: TextSelection.collapsed(offset: 6));
    expect(c.selection.affinity, TextAffinity.upstream);
    c.value = const TextEditingValue(text: 'سلام ', selection: TextSelection.collapsed(offset: 5));
    expect(c.selection.affinity, TextAffinity.downstream, reason: 'after Persian or a space nothing changes');
  });
}
