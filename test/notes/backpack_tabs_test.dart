import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/backpack_tabs.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';

import '../tasks/support/app_fonts.dart';

/// The backpack's exams tab (grouped by chapter) and flashcards tab (decks,
/// cards still to pick).

const _chapters = {'ch1': 'فصل ۱ - حرکت بر خط راست', 'ch5': 'فصل ۵ - از ماده به انرژی', 'ch10': 'فصل ۱۰'};

StoreNote _exam(String id, String title, String node, {int? best, int questions = 20}) => StoreNote.fromJson({
      'id': id,
      'kind': 'EXAM',
      'title': title,
      'subject': node == 'ch1' ? 'فیزیک' : 'زیست',
      'grade': 12,
      'questionCount': questions,
      'owned': true,
      'tags': [
        {'kind': 'CHAPTER', 'title': _chapters[node]},
        {'kind': 'NEW_KIND', 'title': 'x'},
      ],
      'progress': {'bestExamPercent': best},
    });

final _exams = [
  _exam('e1', 'آزمون جامع فصل ۱', 'ch1', questions: 40),
  _exam('e2', 'مبحثی: سرعت متوسط', 'ch1', best: 80, questions: 15),
  _exam('e3', 'مبحثی: نمودار مکان-زمان', 'ch1', best: 65),
  _exam('e4', 'مبحثی: سرعت لحظه‌ای', 'ch1'),
  _exam('e5', 'مبحثی: شتاب', 'ch1'),
  _exam('e6', 'آزمون فصل ۵', 'ch5', best: 72, questions: 40),
  StoreNote.fromJson({'id': 'e7', 'kind': 'EXAM', 'title': 'آزمون بدون جا', 'subject': 'شیمی', 'grade': 11, 'owned': true}),
];

final _note = StoreNote.fromJson({
  'id': 'n1',
  'kind': 'NOTE',
  'title': 'حرکت بر خط راست',
  'subject': 'فیزیک',
  'cardCount': 120,
  'owned': true,
  'progress': {'cardsInBox': 4},
});

class _FakeRepo implements NotesRepository {
  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => exams ? _exams : [_note];

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  final renamed = <(String, String)>[];
  final removed = <ReviewBoxNote>[];

  @override
  Future<int> renameFreeDeck(String subject, String name) async {
    renamed.add((subject, name));
    return 8;
  }

  @override
  Future<int> removeDeck(ReviewBoxNote deck) async {
    removed.add(deck);
    final b = NotesStore.instance.box;
    NotesStore.instance.set(ReviewBox(
      dueToday: b.dueToday,
      total: b.total - deck.total,
      levels: b.levels,
      streakDays: b.streakDays,
      reviewedToday: b.reviewedToday,
      notes: [
        for (final n in b.notes)
          if (n.noteId != deck.noteId || n.subject != deck.subject) n
      ],
    ));
    return deck.total;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _box = ReviewBox(
  dueToday: 7,
  total: 46,
  levels: [10, 10, 10, 6, 10],
  streakDays: 3,
  reviewedToday: 0,
  forecast: [7, 3, 2, 0, 0, 0, 0],
  notes: [
    ReviewBoxNote(noteId: 'n1', title: 'حرکت بر خط راست', subject: 'فیزیک', total: 4, due: 4, levels: [4, 0, 0, 0, 0]),
    ReviewBoxNote(noteId: 'n2', title: 'تنفس یاخته‌ای', subject: 'زیست', total: 34, due: 3, levels: [6, 10, 10, 2, 6]),
    ReviewBoxNote(noteId: freeDeckId, title: '', total: 8, due: 0, levels: [2, 0, 2, 2, 2]),
  ],
);

void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => BoxArt.skipRise = true);

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/bp-$name.png').writeAsBytesSync(bytes!);
  }

  Future<void> show(WidgetTester tester, ReviewBox box, {_FakeRepo? repo}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    NotesStore.instance.attach(repo ?? _FakeRepo());
    NotesStore.instance.set(box);
    await tester.pumpWidget(const RepaintBoundary(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: AppTabsShell(tabs: [NotesScreen()], titles: null))),
    ));
    await tester.pumpAndSettle();
    // Load the pictures (the box art) so a shot shows them.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
  }

  test('exam sets group by chapter tag, in number order, the untagged last', () {
    final groups = groupExams([_exam('e9', 'آزمون فصل ۱۰', 'ch10'), ..._exams]);
    expect([for (final g in groups) g.title], ['فصل ۵ - از ماده به انرژی', 'فصل ۱۰', 'فصل ۱ - حرکت بر خط راست', 'شیمی']);
    expect(groups[2].place, 'فیزیک دوازدهم');
    expect(groups[2].exams.length, 5);
  });

  test('cards left come from the shelf copy', () {
    expect(_note.cardsLeft, 116);
    // An older server sends no count: nothing is offered.
    expect(StoreNote.fromJson({'id': 'x', 'title': '', 'cardCount': 9, 'owned': true, 'progress': {}}).cardsLeft, 0);
  });

  testWidgets('with cards due it opens on the flashcards, with the cards to pick', (tester) async {
    await show(tester, _box);
    expect(find.text('دسته‌ها'), findsOneWidget);
    expect(find.text('+ ۱۱۶ کارت دیگه'), findsOneWidget);
    expect(find.text('کارت‌های آزاد'), findsOneWidget);
    // Today's review on top, then the store on its card decks.
    final strip = find.byKey(const ValueKey('today-strip'));
    expect(find.descendant(of: strip, matching: find.text('۷ کارت برای مرور امروز')), findsOneWidget);
    expect(find.descendant(of: strip, matching: find.text('۳ روز')), findsOneWidget);
    expect(find.descendant(of: strip, matching: find.text('مرور')), findsOneWidget);
    expect(find.text('فلش‌کارت‌های آماده'), findsOneWidget);
    expect(tester.getTopLeft(strip).dy, lessThan(tester.getTopLeft(find.byType(StoreBanner)).dy));
    // The whole box is one row at the foot.
    expect(find.byKey(const ValueKey('cards-box')), findsOneWidget);
    // Each deck's count says it is today's.
    expect(find.text('۴ تا امروز'), findsOneWidget);
    expect(find.text('همهٔ جعبه'), findsNothing);
    expect(find.text('کارت تازه'), findsOneWidget);
    // Decks with cards due come first; the finished ones go under a heading.
    final y = (String t) => tester.getTopLeft(find.text(t)).dy;
    expect(y('تنفس یاخته‌ای'), lessThan(y('برای امروز تموم شده')));
    expect(y('برای امروز تموم شده'), lessThan(y('کارت‌های آزاد')));
    expect(find.text('تموم'), findsOneWidget);
    await shoot(tester, 'cards');
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    await shoot(tester, 'cards-bottom');
  });

  testWidgets('nothing due: no start button, every deck under «تموم»', (tester) async {
    await show(
        tester,
        ReviewBox(
          dueToday: 0,
          total: 46,
          levels: _box.levels,
          streakDays: 3,
          reviewedToday: 7,
          forecast: _box.forecast,
          notes: [for (final n in _box.notes) ReviewBoxNote(noteId: n.noteId, title: n.title, subject: n.subject, total: n.total, due: 0, levels: n.levels)],
        ));
    // With nothing due the backpack opens on the notes.
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
    // The strip turns green, with no button.
    expect(find.text('مرور امروز تمام شد'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('today-strip')), matching: find.text('مرور')), findsNothing);
    // Nothing above them, so no «برای امروز تموم شده» heading.
    expect(find.text('برای امروز تموم شده'), findsNothing);
    expect(find.text('تموم'), findsNWidgets(3));
    await shoot(tester, 'cards-done');
  });

  testWidgets('a long press on a deck renames or deletes it', (tester) async {
    final repo = _FakeRepo();
    await show(tester, _box, repo: repo);

    // Own cards: rename and delete.
    await tester.longPress(find.text('کارت‌های آزاد'));
    await tester.pumpAndSettle();
    expect(find.text('تغییر اسم دسته'), findsOneWidget);
    expect(find.text('پاک کردن دسته، با ۸ کارتش'), findsOneWidget);
    await shoot(tester, 'deck-sheet-free');
    await tester.tap(find.text('تغییر اسم دسته'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'شیمی ۳');
    await tester.pumpAndSettle();
    await shoot(tester, 'deck-rename');
    await tester.tap(find.text('ذخیره'));
    await tester.pumpAndSettle();
    expect(repo.renamed, [('', 'شیمی ۳')]);

    // A note's deck goes by the note's name: it only leaves the box.
    await tester.longPress(find.text('تنفس یاخته‌ای'));
    await tester.pumpAndSettle();
    expect(find.text('تغییر اسم دسته'), findsNothing);
    expect(find.text('برداشتن از جعبه'), findsOneWidget);
    await shoot(tester, 'deck-sheet-note');
    await tester.tap(find.text('برداشتن از جعبه'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('تنفس یاخته‌ای'), findsNothing);
    expect(find.text('برگردون'), findsOneWidget);
    await shoot(tester, 'deck-undo');
    await tester.tap(find.text('برگردون'));
    await tester.pumpAndSettle();
    expect(find.text('تنفس یاخته‌ای'), findsOneWidget);
    expect(repo.removed, isEmpty);

    // Without undo it goes when the wait ends.
    await tester.longPress(find.text('تنفس یاخته‌ای'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('برداشتن از جعبه'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect([for (final d in repo.removed) d.noteId], ['n2']);
    expect(find.text('تنفس یاخته‌ای'), findsNothing);
  });

  testWidgets('the exams tab groups by chapter and opens the rest', (tester) async {
    await show(tester, ReviewBox.empty);
    expect(find.text('قفسه‌ی من'), findsOneWidget);
    await tester.tap(find.text('آزمون‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('آزمون‌های من'), findsOneWidget);
    expect(find.text('فصل ۱ - حرکت بر خط راست'), findsOneWidget);
    expect(find.text('فیزیک دوازدهم'), findsOneWidget);
    expect(find.text('۸۰٪'), findsOneWidget);
    expect(find.text('۲ آزمون دیگه'), findsOneWidget);
    await shoot(tester, 'exams');
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('۲ آزمون دیگه'));
    await tester.pumpAndSettle();
    expect(find.text('مبحثی: شتاب'), findsOneWidget);
    // Exams are no longer on the shelf.
    await tester.drag(find.byType(ListView).first, const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(find.text('جزوه‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('آزمون جامع فصل ۱'), findsNothing);
  });
}
