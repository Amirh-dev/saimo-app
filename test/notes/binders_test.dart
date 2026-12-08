import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

CurriculumNode n(String id, String title, [String? parent]) => CurriculumNode(id: id, title: title, parentId: parent);

StoreNote bought(String id, String? node) => StoreNote(
      id: id,
      code: id,
      title: id,
      subject: '',
      grade: 12,
      priceToman: 0,
      sectionCount: 1,
      questionCount: 0,
      cardCount: 0,
      owned: true,
      nodeId: node,
    );

/// major → grade → subject → chapter → topic, with «فیزیک ۳» in two majors.
final tree = [
  n('t', 'تجربی'),
  n('t12', 'دوازدهم', 't'),
  n('phy', 'فیزیک ۳', 't12'),
  n('ch1', 'حرکت بر خط راست', 'phy'),
  n('tp1', 'جابه‌جایی', 'ch1'),
  n('tp2', 'سرعت متوسط', 'ch1'),
  n('tp3', 'شتاب ثابت', 'ch1'),
  n('ch2', 'دینامیک', 'phy'),
  n('tp4', 'قانون دوم', 'ch2'),
  n('chem', 'شیمی ۳', 't12'),
  n('c1', 'اسیدها', 'chem'),
  n('c1a', 'pH', 'c1'),
  n('r', 'ریاضی'),
  n('r12', 'دوازدهم', 'r'),
  n('phyR', 'فیزیک ۳', 'r12'),
  n('rch1', 'حرکت', 'phyR'),
  n('rtp1', 'سرعت', 'rch1'),
];

void main() {
  final index = CurriculumIndex(tree);

  test('subjects are the nodes two levels above the leaves', () {
    expect(index.subjects.map((s) => s.id), ['phy', 'chem', 'phyR']);
    expect(index.children('phy').map((c) => c.id), ['ch1', 'ch2']);
  });

  test('same-named subjects are told apart by the nearest differing place', () {
    expect(index.label(index.node('phy')!), 'فیزیک ۳ (تجربی)');
    expect(index.label(index.node('phyR')!), 'فیزیک ۳ (ریاضی)');
    expect(index.label(index.node('chem')!), 'شیمی ۳');
  });

  test('place finds subject, chapter and topic', () {
    final p = index.place('tp3')!;
    expect([p.subject.id, p.chapter?.id, p.topic?.id], ['phy', 'ch1', 'tp3']);
    expect(index.place('ch2')!.topic, isNull);
    expect(index.place('phy')!.chapter, isNull);
    // Above the subjects, or unknown: no place.
    expect(index.place('t12'), isNull);
    expect(index.place('gone'), isNull);
    expect(index.place(null), isNull);
  });

  test('a tree without topics uses the nodes above the leaves', () {
    final flat = CurriculumIndex([n('s', 'زیست'), n('a', 'فصل ۱', 's'), n('b', 'فصل ۲', 's')]);
    expect(flat.subjects.map((s) => s.id), ['s']);
    expect(flat.place('b')!.chapter!.id, 'b');
  });

  test('binders: one per subject in tree order, then the rest', () {
    final own = [
      OwnNote(id: 'o1', title: 'شتاب', nodeId: 'tp3'),
      OwnNote(id: 'o2', title: 'pH', nodeId: 'c1a'),
      OwnNote(id: 'o3', title: 'آزاد'),
      OwnNote(id: 'o4', title: 'کل تجربی', nodeId: 't'),
    ];
    final binders = buildBinders(index, own, [bought('b1', 'tp2'), bought('b2', null)]);
    expect(binders.map((b) => b.subject?.id), ['phy', 'chem', null]);
    expect(binders.first.own.single.id, 'o1');
    expect(binders.first.bought.single.id, 'b1');
    expect(binders.first.chapters(index), 1);
    expect(binders.last.label, 'بقیه');
    expect(binders.last.own.map((o) => o.id), ['o3', 'o4']);
    expect(binders.last.bought.single.id, 'b2');
  });

  test('no loose notes: no «بقیه»', () {
    final binders = buildBinders(index, [OwnNote(id: 'o1', title: 'x', nodeId: 'ch1')], const []);
    expect(binders.map((b) => b.subject?.id), ['phy']);
  });

  test('binder layout follows the textbook', () {
    final own = [
      OwnNote(id: 'o1', title: 'شتاب', nodeId: 'tp3'),
      OwnNote(id: 'o2', title: 'کل فصل', nodeId: 'ch1'),
      OwnNote(id: 'o3', title: 'کل کتاب', nodeId: 'phy'),
    ];
    final binder = buildBinders(index, own, [bought('b1', 'tp2')]).first;
    final layout = BinderLayout(index, binder);
    expect(layout.own.single.id, 'o3');
    expect(layout.chapters.map((c) => c.chapter.id), ['ch1', 'ch2']);
    final ch1 = layout.chapters.first;
    expect(ch1.own.single.id, 'o2');
    expect(ch1.topics.map((t) => t.count), [0, 1, 1]);
    expect(ch1.filledTopics, 2);
    expect(ch1.count, 3);
    expect(layout.topics, 4);
    expect(layout.filledTopics, 2);
  });

  test('a bad tree with a loop does not hang', () {
    final looped = CurriculumIndex([n('a', 'A', 'b'), n('b', 'B', 'a')]);
    looped.place('a'); // returns at all
  });
}
