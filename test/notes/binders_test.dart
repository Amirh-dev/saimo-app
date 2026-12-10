import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

StoreNote bought(String id, {String subject = ''}) => StoreNote(
      id: id,
      code: id,
      title: id,
      subject: subject,
      grade: 12,
      priceToman: 0,
      sectionCount: 1,
      questionCount: 0,
      cardCount: 0,
      owned: true,
    );

/// A written note unless [blocks] is 0 (a topic only named).
OwnNote own(String id, String subject, [String chapter = '', int blocks = 3, String made = '']) =>
    OwnNote(id: id, title: id, subject: subject, chapter: chapter, blockCount: blocks, createdAt: made);

void main() {
  test('a name is the same however it was typed', () {
    expect(placeKey(' فيزيك  ۳ '), placeKey('فیزیک 3'));
    expect(placeKey('زیست‌شناسی'), placeKey('زیست شناسی'));
    expect(placeKey(''), '');
  });

  test('binders: one per subject as typed, newest first, then the rest', () {
    final binders = buildBinders([
      own('a', 'شیمی', 'اسیدها'),
      own('b', 'فیزیک', 'فصل ۱'),
      own('c', ' شيمي ', ''),
      own('d', ''),
    ], [
      bought('s1', subject: 'زیست'),
      bought('s2', subject: 'فیزیک'),
    ]);
    expect(binders.map((b) => b.label), ['شیمی', 'فیزیک', 'زیست', '']);
    expect(binders.first.count, 2);
    expect(binders.last.loose, isTrue);
    expect(binders.last.own.single.id, 'd');
    // Bought notes go by their store subject, without a chapter.
    expect(binders[1].chapters.map((c) => c.name), ['', 'فصل ۱']);
  });

  test('chapters in the order they were made; numbered ones keep number order', () {
    final b = buildBinders([
      own('a', 'فیزیک', 'دینامیک', 3, '2026-12-03T10:00:00Z'),
      own('b', 'فیزیک', 'حرکت', 3, '2026-12-01T10:00:00Z'),
      own('c', 'فیزیک', '', 3, '2026-11-01T10:00:00Z'),
      own('d', 'فیزیک', 'فصل ۱۰', 3, '2026-12-02T10:00:00Z'),
      own('e', 'فیزیک', 'فصل ۲', 3, '2026-12-05T10:00:00Z'),
      own('f', 'فیزیک', 'حرکت', 3, '2026-12-04T10:00:00Z'),
    ], const [])
        .single;
    // Notes without a chapter head the binder. Then by time: حرکت, فصل ۱۰,
    // دینامیک, فصل ۲; the numbered two swap places.
    expect(b.chapters.map((c) => c.name), ['', 'حرکت', 'فصل ۲', 'دینامیک', 'فصل ۱۰']);
    expect(b.chapters[1].count, 2);
    expect(b.named.map((c) => c.name), ['حرکت', 'فصل ۲', 'دینامیک', 'فصل ۱۰']);
    expect(b.namedChapters, 4);
  });

  test('without times (an older server): numbered first, then by name', () {
    final b = buildBinders([own('a', 'فیزیک', 'فصل ۱۰'), own('b', 'فیزیک', 'فصل ۲'), own('c', 'فیزیک', 'مرور')], const []).single;
    expect(b.chapters.map((c) => c.name), ['فصل ۲', 'فصل ۱۰', 'مرور']);
  });

  test('topics keep the order they were typed; named ones are pending', () {
    // The list comes newest first; the binder puts them back in order.
    final b = buildBinders([
      own('آونگ', 'فیزیک', 'نوسان', 0, '2026-12-09T10:00:03Z'),
      own('انرژی', 'فیزیک', 'نوسان', 0, '2026-12-09T10:00:02Z'),
      own('نوسان ساده', 'فیزیک', 'نوسان', 4, '2026-12-09T10:00:01Z'),
      own('خلاصه', 'فیزیک', '', 0, '2026-12-01T10:00:00Z'),
    ], const [])
        .single;
    final c = b.named.single;
    expect(c.own.map((n) => n.title), ['نوسان ساده', 'انرژی', 'آونگ']);
    expect(c.pending.map((n) => n.title), ['انرژی', 'آونگ']);
    expect(c.written, 1);
    expect(b.pendingCount, 3);
  });

  test('chapters the student moved keep their places, before the unmoved', () {
    OwnNote placed(String id, String chapter, int order) =>
        OwnNote(id: id, title: id, subject: 'فیزیک', chapter: chapter, blockCount: 3, createdAt: '2026-12-0${id.length}T10:00:00Z', chapterOrder: order);
    final b = buildBinders([
      placed('a', 'حرکت', 2),
      placed('bb', 'دینامیک', 1),
      placed('ccc', 'نوسان', 0),
      placed('dddd', 'دینامیک', 1),
    ], const [])
        .single;
    expect(b.chapters.map((c) => c.name), ['دینامیک', 'حرکت', 'نوسان']);
    expect(b.chapters.first.order, 1);
    expect(b.holds('ccc'), isTrue);
    expect(b.holds('zz'), isFalse);
  });

  List<String> names(List<PlaceChip> chips) => [for (final c in chips) c.name];

  test('subject chips: the student\'s binders by use, then the usual subjects', () {
    final s = subjectSuggestions([own('a', 'شیمی'), own('b', 'هندسه'), own('c', 'هندسه'), own('d', 'فيزيك ۳')], [bought('x', subject: 'زیست')]);
    expect(names(s).take(4), ['هندسه', 'شیمی', 'فيزيك ۳', 'زیست']);
    expect(names(s), contains('ادبیات'));
    expect(names(s).where((n) => placeKey(n) == placeKey('زیست')), hasLength(1));
  });

  test('chapter chips: the chapters the student made in that subject', () {
    final own0 = [own('a', 'فیزیک ۳', 'مرور فصل ۱'), own('b', 'فیزیک ۳', 'حرکت'), own('c', 'فیزیک ۳', 'حرکت'), own('d', 'شیمی', 'اسیدها')];
    expect(names(chapterSuggestions('فيزيك ۳', own0)), ['حرکت', 'مرور فصل ۱']);
    expect(chapterSuggestions('', own0), isEmpty);
  });
}
