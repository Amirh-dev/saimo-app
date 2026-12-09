import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';

/// The pieces of the shown text and whether each takes room on screen.
List<(String, bool)> _pieces(KitTextController c, BuildContext context) {
  final span = c.buildTextSpan(context: context, style: const TextStyle(fontSize: 15, color: Colors.black), withComposing: false);
  return [
    for (final s in span.children!.cast<TextSpan>()) (s.text!, (s.style?.fontSize ?? 15) > 1),
  ];
}

void main() {
  group('wordAt', () {
    test('finds the word around the caret, Persian and English', () {
      const text = 'گلوکز به ATP تبدیل میشه';
      expect(wordAt(text, 2), const TextRange(start: 0, end: 5));
      expect(wordAt(text, 10), const TextRange(start: 9, end: 12));
      // At the end of a word still counts.
      expect(wordAt(text, 5), const TextRange(start: 0, end: 5));
    });

    test('keeps ZWNJ words whole and stops at marks and punctuation', () {
      expect(wordAt('می‌شه', 1), const TextRange(start: 0, end: 5));
      expect(wordAt('**ATP**، تمام', 3), const TextRange(start: 2, end: 5));
      expect(wordAt('یک  دو', 3), isNull);
    });
  });

  group('toggle', () {
    test('with nothing selected, bolds the word at the caret', () {
      final c = KitTextController(text: 'ساختن ATP مهمه');
      c.selection = const TextSelection.collapsed(offset: 7);
      c.toggle('**');
      expect(c.text, 'ساختن **ATP** مهمه');
    });

    test('pressing it again on the bold word takes the bold off', () {
      final c = KitTextController(text: 'ساختن **ATP** مهمه');
      c.selection = const TextSelection.collapsed(offset: 9);
      c.toggle('**');
      expect(c.text, 'ساختن ATP مهمه');
    });

    test('between words it opens a pair with the caret inside', () {
      final c = KitTextController(text: 'الف  ب');
      c.selection = const TextSelection.collapsed(offset: 4);
      c.toggle('==');
      expect(c.text, 'الف ==== ب');
      expect(c.selection, const TextSelection.collapsed(offset: 6));
    });

    test('a selection is still wrapped as before', () {
      final c = KitTextController(text: 'یک دو سه');
      c.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
      c.toggle('**');
      expect(c.text, '**یک دو** سه');
    });
  });

  group('marks act as if they were not there', () {
    // Backspace as the keyboard sends it: one character before the caret.
    void backspace(KitTextController c) {
      final at = c.selection.baseOffset;
      c.value = TextEditingValue(text: c.text.replaceRange(at - 1, at, ''), selection: TextSelection.collapsed(offset: at - 1));
    }

    test('backspace after a bold word takes its last letter, the bold stays', () {
      final c = KitTextController(text: 'یک **دو** سه');
      c.selection = const TextSelection.collapsed(offset: 9);
      backspace(c);
      expect(c.text, 'یک **د** سه');
      backspace(c);
      expect(c.text, 'یک  سه', reason: 'the empty pair goes with the last letter');
    });

    test('backspace right after the opening mark takes the letter before it', () {
      final c = KitTextController(text: 'الف ==ب==');
      c.selection = const TextSelection.collapsed(offset: 6);
      backspace(c);
      expect(c.text, 'الف==ب==');
    });

    test('the caret never rests between the two characters of a mark', () {
      final c = KitTextController(text: 'یک **دو** سه');
      c.selection = const TextSelection.collapsed(offset: 4);
      expect(c.selection.baseOffset, 5);
      c.selection = const TextSelection.collapsed(offset: 8);
      expect(c.selection.baseOffset, 7);
    });
  });

  testWidgets('marks stay out of sight, even with the caret inside', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }));
    final c = KitTextController(text: 'یک **دو** سه ==چهار==');

    c.selection = const TextSelection.collapsed(offset: 0);
    final away = _pieces(c, context);
    expect(away.where((p) => p.$1 == '**' || p.$1 == '==').every((p) => !p.$2), isTrue, reason: 'hidden: $away');
    expect(away.firstWhere((p) => p.$1 == 'دو').$2, isTrue);

    // Inside «دو»: still only the bold shows, never the stars.
    c.selection = const TextSelection.collapsed(offset: 6);
    final inside = _pieces(c, context);
    expect(inside.where((p) => p.$1 == '**' || p.$1 == '==').every((p) => !p.$2), isTrue, reason: 'hidden: $inside');
  });
}
