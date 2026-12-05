import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/features/notes/own_quiz.dart';

/// «خودت رو بسنج»: what gets covered, and the cards a missed part makes.

void main() {
  final h = OwnBlock(type: OwnBlockType.h2, text: 'شتاب');
  final def = OwnBlock(type: OwnBlockType.def, term: 'شتاب متوسط', text: 'تغییر سرعت تقسیم بر زمان');
  final key = OwnBlock(type: OwnBlockType.key, text: 'v = at + v0');
  final keySub = OwnBlock(type: OwnBlockType.key, text: 'x = vt', sub: 'مکان در حرکت یکنواخت');
  final p = OwnBlock(type: OwnBlockType.p, text: 'اگه هم‌جهت باشن ==تندشونده== و اگه نه ==کندشونده== و باز ==تندشونده==.');
  final warn = OwnBlock(type: OwnBlockType.warn, text: 'علامت منفی یعنی کندشونده نیست.');
  final plain = OwnBlock(type: OwnBlockType.p, text: 'متن ساده بدون هایلایت');
  final blocks = [h, def, key, keySub, p, warn, plain];

  test('covers meanings, formulas, highlights and whole traps, in order', () {
    final items = quizItems(blocks);
    expect(items.map((i) => i.part), [
      QuizPart.meaning,
      QuizPart.formula,
      QuizPart.formula,
      QuizPart.highlight,
      QuizPart.highlight,
      QuizPart.highlight,
      QuizPart.trap,
    ]);
    expect(items.where((i) => i.part == QuizPart.highlight).map((i) => i.phrase), ['تندشونده', 'کندشونده', 'تندشونده']);
    expect(items.map((i) => i.id).toSet().length, items.length);
  });

  test('a trap with highlights asks only the highlights', () {
    final w = OwnBlock(type: OwnBlockType.warn, text: 'شتاب ==منفی== همیشه کندشونده نیست.');
    final items = quizItems([w]);
    expect(items.single.part, QuizPart.highlight);
    expect(items.single.phrase, 'منفی');
  });

  test('a missed part becomes a card of its block\'s kind', () {
    final items = quizItems(blocks);
    final meaning = quizCards(items[0], def);
    expect(meaning.single.front, 'شتاب متوسط یعنی چی؟');
    expect(meaning.single.back, 'تغییر سرعت تقسیم بر زمان');

    final formula = quizCards(items[1], key, heading: 'شتاب');
    expect(formula.single.front, 'فرمول شتاب رو بنویس.');
    expect(formula.single.back, 'v = at + v0');
    expect(formula.single.format, 'copy');

    final named = quizCards(items[2], keySub);
    expect(named.single.front, 'مکان در حرکت یکنواخت چیه؟');

    // The third highlight is the second «تندشونده»: that one is the blank.
    final third = quizCards(items[5], p).single;
    expect(third.kind, ReviewKind.cloze);
    final blankAt = third.cloze.indexWhere((c) => c.blank);
    expect(third.cloze[blankAt].text, 'تندشونده');
    expect(third.cloze.take(blankAt).map((c) => c.text).join(), contains('کندشونده'));

    final trap = quizCards(items[6], warn, heading: 'شتاب').single;
    expect(trap.front, 'دام تستی شتاب چی بود؟');
    expect(trap.back, 'علامت منفی یعنی کندشونده نیست.');
  });

  test('asking twice does not make two cards', () {
    final b = OwnBlock(type: OwnBlockType.def, term: 'a', text: 'b');
    final item = quizItems([b]).single;
    b.cards = withQuizCards(b, quizCards(item, b));
    b.cards = withQuizCards(b, quizCards(item, b));
    expect(b.cards.length, 1);

    final w = OwnBlock(type: OwnBlockType.warn, text: 'دام');
    final t = quizItems([w]).single;
    w.cards = withQuizCards(w, quizCards(t, w));
    w.cards = withQuizCards(w, quizCards(t, w));
    expect(w.cards.length, 1);

    final k = OwnBlock(type: OwnBlockType.key, text: 'F = ma');
    final f = quizItems([k]).single;
    k.cards = withQuizCards(k, quizCards(f, k));
    k.cards = withQuizCards(k, quizCards(f, k));
    expect(k.cards.length, 1);
  });
}
