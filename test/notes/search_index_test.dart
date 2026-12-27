import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_search.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

import 'search_scale_data.dart';

/// The search index: names first, the same finds as reading every text, and
/// quick with far more than anyone has.
void main() {
  ReviewItem card(String id, String q, String a) =>
      ReviewItem(id: id, noteId: 'd', noteTitle: 'خون', source: ReviewSource.card, front: q, back: a, level: 1, intervals: const []);

  test('names first, then headings, then questions, then answers', () {
    final note = OwnNote(id: 'n', title: 'جمع‌بندی', blocks: [
      OwnBlock(id: 'p', type: OwnBlockType.p, text: 'شتاب'),
      OwnBlock(id: 'h', type: OwnBlockType.h2, text: 'دربارهٔ شتاب'),
    ]);
    final index = SearchIndex()
      ..putNow('cards', cardDocs([card('answer', 'تغییر سرعت در زمان؟', 'شتاب'), card('question', 'شتاب چیست؟', 'تغییر سرعت در زمان')]))
      ..putNow('own', ownNoteBlocks(note))
      ..putNow('titles', [
        deckTitle(const ReviewBoxNote(noteId: freeDeckId, title: '', subject: 'شتاب‌ها', total: 3, due: 0)),
        ownNoteTitle(OwnNote(id: 'm', title: 'حرکت با شتاب ثابت')),
      ]);
    // The deck's name only begins with the word, and still comes before every
    // exact match inside a text.
    expect([for (final h in index.search('شتاب')) h.doc.deck != null ? 'deck' : h.doc.card?.id ?? h.doc.blockId ?? h.doc.noteId], ['m', 'deck', 'h', 'p', 'question', 'answer']);
  });

  test('a group is replaced or dropped alone', () async {
    final index = SearchIndex();
    await index.put('a', cardDocs([card('1', 'گویچه', '')]));
    await index.put('b', cardDocs([card('2', 'گویچه', '')]));
    await index.put('a', cardDocs([card('3', 'گردیزه', '')]));
    expect(index.search('گویچه').single.doc.card!.id, '2');
    index.remove('b');
    expect(index.search('گویچه'), isEmpty);
    expect(index.length, 1);
  });

  test('finds and marks exactly what reading every text finds', () {
    final docs = [
      ...cardDocs(manyCards(250)),
      for (final n in manyNotes(6)) ...[ownNoteTitle(n), ...ownNoteBlocks(n)],
      ...cardDocs([
        card('x', r'اگر $x=2$ باشد هم جهت 🫁قلب 𝑥', 'مي‌شود كلاس'),
        card('y', 'pH خون', 'سرعت v و VMax؛ ۱۲٫۵'),
      ]),
    ];
    final index = SearchIndex()..putNow('', docs);
    final r = Random(3);
    final queries = ['شتاب م', 'x=2', '=', 'همجهت', 'قلب', 'v', 'سرعت v', 'vmax', 'میشود', 'كلاس', '12', 'در از', 'شتاب در', 'میتکندری', 'ph', 'زز', 'شتاب ززز'];
    for (var i = 0; i < 150; i++) {
      // A piece of a real text, cut anywhere, sometimes with a letter lost.
      final t = docs[r.nextInt(docs.length)].text;
      final from = r.nextInt(t.length), len = 2 + r.nextInt(14);
      var q = t.substring(from, min(t.length, from + len));
      if (i % 4 == 0 && q.length > 5) q = q.replaceRange(3, 4, '');
      queries.add(q);
    }
    var some = 0;
    for (final q in queries) {
      final plain = <SearchDoc, int>{};
      if (searchNormal(q.trim()).text.length >= 2) {
        for (final loose in [false, true]) {
          if (plain.isNotEmpty) break;
          for (final d in docs) {
            final m = searchMatch(d.text, q, loose: loose);
            if (m != null) plain[d] = m.score;
          }
        }
      }
      final hits = index.search(q);
      expect({for (final h in hits) h.doc: h.score % 10}, plain, reason: '«$q»');
      for (final h in hits.take(5)) {
        expect(h.marks, isNotEmpty, reason: '«$q»');
      }
      if (hits.isNotEmpty) some++;
    }
    expect(some, greaterThan(100));
  });

  test('5000 cards and 300 long notes: quick to search, read in small slices', () async {
    final cards = manyCards(5000);
    final notes = manyNotes(300);
    final index = SearchIndex();
    // What a phone would have to skip frames for: the longest stretch without
    // a pause.
    var longest = 0;
    final beat = Stopwatch()..start();
    var reading = true;
    Future<void> watch() async {
      while (reading) {
        await Future<void>.delayed(Duration.zero);
        longest = max(longest, beat.elapsedMilliseconds);
        beat.reset();
      }
    }

    final watching = watch();
    final read = Stopwatch()..start();
    await index.put('titles', [for (final n in notes) ownNoteTitle(n)]);
    await index.put('cards', cardDocs(cards));
    for (final n in notes) {
      await index.put('own:${n.id}', ownNoteBlocks(n));
    }
    read.stop();
    reading = false;
    await watching;
    expect(index.length, 17300);

    final took = <String, double>{};
    for (final q in ['شت', 'شتاب', 'شتاب متوسط', 'میتوکندری', 'گویچه قرمز', 'میتکندری', 'کککککک']) {
      final times = [
        for (var i = 0; i < 5; i++)
          () {
            final s = Stopwatch()..start();
            // With the first screen of results cut.
            for (final h in index.search(q).take(20)) {
              h.snippet;
            }
            return s.elapsedMicroseconds / 1000;
          }()
      ]..sort();
      took[q] = times[2];
    }
    // ignore: avoid_print
    print('read ${index.length} texts in ${read.elapsedMilliseconds} ms, longest stretch $longest ms; search: $took ms');
    // Before the index these took 400-2000 ms here. Far above what it takes
    // now, so a busy machine doesn't fail it.
    expect(took.values.reduce(max), lessThan(80));
    expect(longest, lessThan(120));
  });
}
