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

  test('a word that shows up twice: the picked one is hidden, not the first', () {
    final b = OwnBlock(type: OwnBlockType.warn, text: 'ATP «خالص» گلیکولیز ۲ ATP است.');
    final text = pickText(b);
    final words = wordsOf(text);
    final second = words.lastIndexWhere((w) => w.word.startsWith('ATP'));
    final picks = picksFromWords(text, {second});
    expect(picks, ['ATP#1'], reason: 'punctuation stays out, and it is the second ATP');
    final card = makeCards(b, formatsFor(b.type).first, picks: picks).single;
    expect(card.question, 'ATP «خالص» گلیکولیز ۲ … است.');
    expect(wordsFromPicks(text, picks), {second});
    // Older cards (a bare word) still mean the first one.
    expect(makeCards(b, formatsFor(b.type).first, picks: ['ATP']).single.question, '… «خالص» گلیکولیز ۲ ATP است.');
  });

  test('words next to each other make one blank; quotes stay visible', () {
    final b = OwnBlock(type: OwnBlockType.p, text: 'انرژی از «زنجیره الکترون» میاد');
    final text = pickText(b);
    final picks = picksFromWords(text, {2, 3});
    expect(picks, ['زنجیره الکترون']);
    final card = makeCards(b, formatsFor(b.type).first, picks: picks).single;
    expect(card.answer, 'زنجیره الکترون');
    expect(card.question, 'انرژی از «…» میاد');
  });

  test('a list block can have blanks', () {
    final b = OwnBlock(type: OwnBlockType.ul, items: ['میتوکندری', 'کلروپلاست']);
    final f = formatsFor(b.type).firstWhere((f) => f.input == FormatInput.pick);
    final cards = makeCards(b, f, picks: picksFromWords(pickText(b), {1}));
    expect(cards.single.answer, 'کلروپلاست');
  });

  test('a question in my own words stays when the block changes', () {
    final b = OwnBlock(type: OwnBlockType.def, term: 'گلیکولیز', text: 'شکستن گلوکز');
    b.cards = makeCards(b, formatsFor(b.type).first);
    b.cards = [b.cards.single.withAsk('گلیکولیز کجا و چطوره؟')];
    b.text = 'شکستن گلوکز تو سیتوپلاسم';
    b.cards = rebuildCards(b);
    expect(b.cards.single.front, 'گلیکولیز کجا و چطوره؟');
    expect(b.cards.single.back, 'شکستن گلوکز تو سیتوپلاسم');
    expect(OwnCard.fromJson(b.cards.single.toJson()).ask, 'گلیکولیز کجا و چطوره؟');
  });

  test('«همه در یک کارت»: picked words make one cloze card with every blank, which survives edits', () {
    final b = OwnBlock(type: OwnBlockType.tip, text: 'کربس دو دور می‌چرخه چون دو استیل ساخته میشه');
    final f = formatsFor(b.type).first;
    final cards = makeCards(b, f, picks: ['دو دور', 'استیل'], together: true);
    expect(cards, hasLength(1));
    final c = cards.single;
    expect(c.kind, ReviewKind.cloze);
    expect(c.cloze.where((p) => p.blank).map((p) => p.text), ['دو دور', 'استیل']);
    expect(c.question, 'کربس … می‌چرخه چون دو … ساخته میشه');
    expect(c.param, contains(pickJoin));
    b.cards = cards;
    expect(cardsTogether(b, f), isTrue);
    // The sheet shows both blanks picked again.
    final words = wordsOf(pickText(b));
    expect(wordsFromPicks(pickText(b), [c.param]).map((i) => words[i].word).toList()..sort(), ['استیل', 'دور', 'دو']..sort());
    // An edit keeps the card; a blank whose word is gone drops out of it.
    b.text = 'کربس دو دور می‌چرخه چون دو مولکول ساخته میشه';
    b.cards = rebuildCards(b);
    expect(b.cards.single.id, c.id);
    expect(b.cards.single.cloze.where((p) => p.blank).map((p) => p.text), ['دو دور']);
    // Off: one card per blank, as before.
    expect(makeCards(b, f, picks: ['دو دور', 'مولکول']), hasLength(2));
  });

  test('«همه در یک کارت» on a picture: one card asking every برچسب', () {
    final b = OwnBlock(type: OwnBlockType.figure, image: 'k1');
    final f = formatsFor(b.type).first;
    const boxes = [ReviewMask(x: 1, y: 1, w: 10, h: 10, label: 'هسته', target: false), ReviewMask(x: 50, y: 50, w: 10, h: 10, label: 'غشا', target: false)];
    final one = makeCards(b, f, boxes: boxes, together: true);
    expect(one, hasLength(1));
    expect(one.single.masks.every((m) => m.target), isTrue);
    b.cards = one;
    expect(cardsTogether(b, f), isTrue);
    final each = makeCards(b, f, boxes: boxes);
    expect(each, hasLength(2));
    expect(each.map((c) => c.masks.where((m) => m.target).length), [1, 1]);
  });

  test('selected text while reading maps to the words to hide', () {
    const text = 'گلیکولیز از هر گلوکز دو ATP خالص می‌سازه.';
    final words = wordsOf(text);
    List<String> of(Set<int> s) => [for (final i in s.toList()..sort()) words[i].word];
    expect(of(selectedWords(text, 'دو ATP')), ['دو', 'ATP']);
    expect(of(selectedWords(text, 'سازه')), ['می‌سازه.'], reason: 'part of a word picks the word');
    expect(of(selectedWords(text, 'گلیکولیز\nگلوکز')),['گلیکولیز', 'گلوکز'], reason: 'not found as is: word by word');
    expect(selectedWords(text, 'میتوکندری'), isEmpty);
    expect(selectedWords(text, '  '), isEmpty);
  });

  test('a kind the block has nothing for is not offered', () {
    final steps = OwnBlock(type: OwnBlockType.steps, items: ['گلیکولیز', 'کربس']);
    expect(usableFormats(steps).map((f) => f.key), ['next', 'order'], reason: 'no step has «:»');
    steps.items = ['گلیکولیز: تو سیتوپلاسم', 'کربس'];
    expect(usableFormats(steps).map((f) => f.key), ['next', 'order', 'each']);
    final pic = OwnBlock(type: OwnBlockType.figure, image: 'k1');
    expect(usableFormats(pic).map((f) => f.key), ['boxes'], reason: 'no caption yet');
    expect(usableFormats(OwnBlock(type: OwnBlockType.figure)), isEmpty, reason: 'no picture: no card button at all');
  });
}

