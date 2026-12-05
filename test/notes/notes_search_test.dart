import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_search.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

void main() {
  final note = OwnNote(id: 'n1', title: 'حرکت؛ خلاصهٔ خودم', blocks: [
    OwnBlock(id: 'h', type: OwnBlockType.h2, text: 'شتاب'),
    OwnBlock(id: 'd', type: OwnBlockType.def, term: 'شتاب متوسط', text: 'تغییر سرعت تقسیم بر **مدت زمان**'),
    OwnBlock(id: 'p', type: OwnBlockType.p, text: 'حرکت ==تندشونده== می‌شود وقتی ۲ بردار هم‌جهت باشند.'),
    OwnBlock(id: 'u', type: OwnBlockType.ul, items: ['میتوکندری', 'كلروپلاست']),
  ]);
  final docs = ownNoteDocs(note);

  test('finds own blocks with the heading in the source line, marks stripped', () {
    final hits = searchDocs(docs, 'مدت زمان');
    expect(hits.single.doc.blockId, 'd');
    expect(hits.single.doc.source, 'حرکت؛ خلاصهٔ خودم، شتاب');
    expect(hits.single.snippet, isNot(contains('**')));
    expect(hits.single.snippet.substring(hits.single.start, hits.single.end), 'مدت زمان');
  });

  test('Arabic letters, half-spaces and digits do not get in the way', () {
    expect(searchDocs(docs, 'کلروپلاست').single.doc.blockId, 'u'); // typed with ک, stored with ك
    expect(searchDocs(docs, 'میشود').single.doc.blockId, 'p'); // no half-space typed
    expect(searchDocs(docs, '2 بردار').single.doc.blockId, 'p'); // ASCII digit for ۲
    expect(searchDocs(docs, 'هم جهت'), isEmpty); // a space is not a half-space
  });

  test('titles come first, then whole words', () {
    final hits = searchDocs(docs, 'شتاب');
    expect(hits.first.doc.blockId, 'h'); // a whole-word heading
    expect(hits.map((h) => h.doc.blockId), containsAll(['h', 'd']));
    expect(searchDocs(docs, 'حرکت').first.doc.blockId, isNull); // the note's title
  });

  test('one letter finds nothing; long text is cut around the match', () {
    expect(searchDocs(docs, 'ش'), isEmpty);
    final long = SearchDoc(kind: SearchKind.own, noteId: 'x', blockId: 'b', source: '', text: '${'الف ' * 40}هدف${' ب' * 40}');
    final hit = searchDocs([long], 'هدف').single;
    expect(hit.snippet.startsWith('…'), isTrue);
    expect(hit.snippet.endsWith('…'), isTrue);
    expect(hit.snippet.substring(hit.start, hit.end), 'هدف');
  });

  test('cards and bought sections are searchable', () {
    const card = ReviewItem(
      id: 'c1',
      noteId: 'b1',
      noteTitle: 'فیزیک ۱۲',
      source: ReviewSource.card,
      front: 'یکای شتاب چیه؟',
      back: 'متر بر مجذور ثانیه',
      level: 1,
      intervals: [],
    );
    final hits = searchDocs(cardDocs([card]), 'مجذور');
    expect(hits.single.doc.card?.id, 'c1');
    expect(hits.single.doc.source, 'فلش‌کارت، فیزیک ۱۲');
    final sections = boughtNoteDocs(
      const StoreNote(id: 'b1', code: 'N-1', title: 'فیزیک ۱۲', subject: 'فیزیک', grade: 12, priceToman: 0, sectionCount: 2, questionCount: 0, cardCount: 0, owned: true),
      const [
        NoteSection(key: 's1', title: 'حرکت با شتاب ثابت', free: false, read: false, locked: false),
        NoteSection(key: 's2', title: 'شتاب قفل', free: false, read: false, locked: true),
      ],
    );
    expect(searchDocs(sections, 'شتاب').map((h) => h.doc.sectionKey), ['s1']);
  });
}
