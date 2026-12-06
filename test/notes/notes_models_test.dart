import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';

void main() {
  test('a question reads its optional source and difficulty', () {
    final q = NoteQuestion.fromJson({
      'key': 'q1', 'type': 'choice', 'text': '؟', 'options': [{'text': 'a'}],
      'source': {'type': 'konkur', 'year': 1402, 'label': 'کنکور ۱۴۰۲'}, 'difficulty': 'hard',
    });
    expect(q.sourceLabel, 'کنکور ۱۴۰۲');
    expect(q.difficulty, NoteDifficulty.hard);
    final bare = NoteQuestion.fromJson({'key': 'q2', 'type': 'typed', 'text': '؟', 'source': null, 'difficulty': 'weird'});
    expect(bare.sourceLabel, isNull);
    expect(bare.difficulty, isNull);
  });

  test('NoteDetail parses the API shape and picks where to continue', () {
    final d = NoteDetail.fromJson({
      'note': {
        'id': 'n1', 'code': 'N-1', 'title': 'فصل ۵', 'subject': 'زیست', 'grade': 12, 'priceToman': 49000,
        'sectionCount': 2, 'questionCount': 11, 'cardCount': 7, 'owned': true,
        'author': {'id': 'a', 'displayName': 'مریم'},
        'progress': {'pretestDone': true, 'sectionsRead': 1, 'sectionCount': 2, 'percent': 50, 'boxCount': 3, 'lastSectionKey': 's1'},
      },
      'sections': [
        {'key': 's1', 'title': 'گلیکولیز', 'free': true, 'read': true, 'locked': false},
        {'key': 's2', 'title': 'کربس', 'free': false, 'read': false, 'locked': false},
      ],
      'pretestCount': 4, 'examCount': 4, 'examMinutes': 6, 'practiceCount': 3, 'hasRecap': true,
      'lastPretest': {'correct': 2, 'wrong': 1, 'skipped': 1},
    });
    expect(d.note.owned, isTrue);
    expect(d.note.author!.displayName, 'مریم');
    expect(d.pretestPending, isFalse);
    expect(d.nextSection!.key, 's2', reason: 'the last opened section is read, so the next unread one');
    expect(d.lastPretest!.percent, 50);
  });

  test('a pre-test not taken keeps the lesson behind it', () {
    final d = NoteDetail.fromJson({
      'note': {'id': 'n', 'title': 't', 'owned': true, 'progress': {'pretestDone': false}},
      'sections': const [],
      'pretestCount': 3,
    });
    expect(d.pretestPending, isTrue);
  });

  test('ReviewItem reads the four waits in rating order', () {
    final item = ReviewItem.fromJson({
      'id': 'c', 'noteID': 'n', 'noteTitle': 't', 'source': 'QUESTION', 'front': 'f', 'back': 'b', 'level': 9,
      'intervals': {'again': 60, 'hard': 330, 'good': 600, 'easy': 1382400},
    });
    expect(item.source, ReviewSource.question);
    expect(item.level, 5, reason: 'levels are clamped to the five compartments');
    expect(item.intervals, [60, 330, 600, 1382400]);
  });

  test('waits read as short Persian labels', () {
    expect(waitLabel(30), 'الان');
    expect(waitLabel(600), '۱۰ دقیقه');
    expect(waitLabel(7200), '۲ ساعت');
    expect(waitLabel(16 * 86400), '۱۶ روز');
    expect(waitLabel(90 * 86400), '۳ ماه');
    expect(priceLabel(0), 'رایگان');
  });

  test('the box summary pads missing compartments', () {
    final box = ReviewBox.fromJson({'dueToday': 2, 'total': 5, 'levels': [3, 2], 'notes': const []});
    expect(box.levels, [3, 2, 0, 0, 0]);
    NotesStore.instance.set(box);
    expect(NotesStore.instance.loaded, isTrue);
    expect(NotesStore.instance.box.dueToday, 2);
    NotesStore.instance.clear();
    expect(NotesStore.instance.loaded, isFalse);
  });

  test('box notes read subject, cover, levels and reviews today (and old servers)', () {
    final box = ReviewBox.fromJson({
      'dueToday': 0, 'total': 9, 'levels': [1, 2, 3, 1, 2], 'notes': [
        {'noteID': 'a', 'title': 'الف', 'subject': 'زیست', 'cover': 'preset:stars', 'total': 9, 'due': 0, 'levels': [1, 2, 3, 1, 2], 'reviewedToday': 4},
        {'noteID': 'b', 'title': 'ب', 'total': 1, 'due': 1},
      ],
    });
    final a = box.notes[0], b = box.notes[1];
    expect([a.subject, a.cover, a.levels, a.reviewedToday, a.doneToday], ['زیست', 'preset:stars', [1, 2, 3, 1, 2], 4, true]);
    expect([b.subject, b.cover, b.levels, b.reviewedToday, b.doneToday], ['', null, [0, 0, 0, 0, 0], 0, false]);
  });
}
