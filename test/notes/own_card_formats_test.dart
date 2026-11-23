import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

void main() {
  test('definition: term to meaning, and it follows edits', () {
    final b = OwnBlock(type: OwnBlockType.def, term: 'گلیکولیز', text: 'شکستن **گلوکز** به دو پیرووات');
    final f = formatsFor(b.type).first;
    expect(f.key, 'term');
    b.cards = makeCards(b, f);
    expect(b.cards.single.front, 'گلیکولیز یعنی چی؟');
    expect(b.cards.single.back, 'شکستن گلوکز به دو پیرووات');
    final id = b.cards.single.id;
    b.text = 'شکستن گلوکز تو سیتوپلاسم';
    b.cards = rebuildCards(b);
    expect(b.cards.single.id, id, reason: 'same card, new face');
    expect(b.cards.single.back, 'شکستن گلوکز تو سیتوپلاسم');
  });

  test('picked words become one cloze card each, and drop out when gone', () {
    final b = OwnBlock(type: OwnBlockType.tip, text: 'کربس دو دور می‌چرخه چون دو استیل ساخته میشه');
    final cards = makeCards(b, formatsFor(b.type).first, picks: ['دو دور', 'استیل']);
    expect(cards, hasLength(2));
    expect(cards.first.kind, ReviewKind.cloze);
    expect(cards.first.question, 'کربس … می‌چرخه چون دو استیل ساخته میشه');
    expect(cards.first.answer, 'دو دور');
    b.cards = cards;
    b.text = 'کربس دو دور می‌چرخه';
    b.cards = rebuildCards(b);
    expect(b.cards, hasLength(1), reason: '«استیل» is no longer in the text');
  });

  test('steps: one «what comes next» card per pair, rebuilt as steps change', () {
    final b = OwnBlock(type: OwnBlockType.steps, items: ['گلیکولیز', 'کربس', 'زنجیره']);
    b.cards = makeCards(b, formatsFor(b.type).first, heading: 'سه مرحله');
    expect(b.cards, hasLength(2));
    expect(b.cards.first.front, 'سه مرحله: بعد از «گلیکولیز» چی میاد؟');
    expect(b.cards.first.back, 'کربس');
    final first = b.cards.first.id;
    b.items.add('تخمیر');
    b.cards = rebuildCards(b, heading: 'سه مرحله');
    expect(b.cards, hasLength(3));
    expect(b.cards.first.id, first);
  });

  test('table rows and comparison sides', () {
    final t = OwnBlock(type: OwnBlockType.table, rows: [
      ['روش', 'کجا', 'اکسیژن؟'],
      ['سطح پیش‌ماده', 'سیتوپلاسم', 'نه'],
    ]);
    final rows = makeCards(t, formatsFor(t.type).first);
    expect(rows.single.front, 'سطح پیش‌ماده؟');
    expect(rows.single.back, 'کجا: سیتوپلاسم\nاکسیژن؟: نه');
    final c = OwnBlock(type: OwnBlockType.compare, cols: [OwnCol(title: 'هوازی', text: '۳۰ ATP'), OwnCol(title: 'بی‌هوازی', text: '۲ ATP')]);
    final sides = makeCards(c, formatsFor(c.type).first);
    expect(sides, hasLength(2));
    expect(sides.last.back, 'بی‌هوازی');
  });

  test('a fixed typo is not a changed answer', () {
    expect(answerChanged('شکستن گلوکز به دو پیرووات', 'شکستن گلوکز به دو پیروات'), isFalse);
    expect(answerChanged('۲ ATP', '۴ ATP خالص'), isTrue);
  });

  test('pasted text turns into blocks', () {
    final blocks = blocksFromPaste('وقتی اکسیژن نباشه تخمیر میشه.\n\n- تخمیر الکلی\n- تخمیر لاکتیکی\n۱. پیرووات CO2 از دست میده\n۲. اتانول ساخته میشه');
    expect(blocks.map((b) => b.type), [OwnBlockType.p, OwnBlockType.ul, OwnBlockType.steps]);
    expect(blocks[1].items, ['تخمیر الکلی', 'تخمیر لاکتیکی']);
    expect(blocks[2].items, hasLength(2));
  });

  test('blocks round-trip through JSON', () {
    final b = OwnBlock(type: OwnBlockType.def, term: 'آنزیم', text: 'پروتئین');
    b.cards = makeCards(b, formatsFor(b.type).first);
    final back = OwnBlock.fromJson(b.toJson());
    expect(back.term, 'آنزیم');
    expect(back.cards.single.front, b.cards.single.front);
  });
}
