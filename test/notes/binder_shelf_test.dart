import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/features/notes/reading_spots.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/binder_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';

import '../tasks/support/app_fonts.dart';

/// Binders: notes grouped by the subject and chapter the student typed. The
/// student builds each binder's table of contents: topics only named show
/// faded, with «بنویس».

StoreNote bought(String id, String title, String subject) => StoreNote(
      id: id,
      code: id,
      title: title,
      subject: subject,
      grade: 12,
      priceToman: 0,
      sectionCount: 4,
      questionCount: 10,
      cardCount: 8,
      owned: true,
      progress: const NoteProgress(pretestDone: true, sectionsRead: 2, sectionCount: 4, percent: 50, boxCount: 0),
    );

class _FakeRepo implements NotesRepository {
  _FakeRepo(this.items);
  final List<StoreNote> items;

  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => exams ? [] : items;

  @override
  Future<List<StoreNote>> myDecks() async => [];

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  /// The notes whose queue was asked for.
  final asked = <String?>[];

  @override
  Future<List<ReviewItem>> reviewQueue({String? noteId, int limit = 50, bool hard = false, String? subject}) async {
    asked.add(noteId);
    return [
      ReviewItem(id: 'c$noteId', noteId: noteId ?? '', noteTitle: 'جزوه', source: ReviewSource.card, front: 'سؤال $noteId', back: 'جواب', level: 1, intervals: const [60, 600, 86400, 86400]),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeOwn implements OwnNotesRepository {
  _FakeOwn(this.notes);
  final List<OwnNote> notes;
  final created = <OwnNote>[];
  final placed = <(String, String, String)>[];

  @override
  Future<List<OwnNote>> list() async => [
        for (final n in notes)
          OwnNote(
            id: n.id,
            title: n.title,
            subject: n.subject,
            chapter: n.chapter,
            cover: n.cover,
            cardCount: n.cardCount,
            blockCount: n.blockCount,
            createdAt: n.createdAt,
            chapterOrder: n.chapterOrder,
          ),
      ];

  final orders = <List<String>>[];
  @override
  Future<void> setChapterOrder(List<List<OwnNote>> order) async {
    orders.add([for (final c in order) c.first.chapter]);
    for (var i = 0; i < order.length; i++) {
      for (final o in order[i]) {
        notes.firstWhere((n) => n.id == o.id).chapterOrder = i + 1;
      }
    }
  }

  @override
  Future<OwnNote> create({required String title, String subject = '', String chapter = '', String cover = '', List<OwnBlock> blocks = const []}) async {
    final note = OwnNote(
        id: 'new${created.length}', title: title, subject: subject, chapter: chapter, cover: cover, blocks: [...blocks], blockCount: blocks.length);
    created.add(note);
    notes.add(note);
    return note;
  }

  @override
  Future<void> setPlace(String id, {required String subject, required String chapter}) async {
    placed.add((id, subject, chapter));
    notes.firstWhere((n) => n.id == id)
      ..subject = subject
      ..chapter = chapter;
  }

  final saved = <String>[];

  @override
  Future<OwnNote> open(String id) async {
    final n = notes.firstWhere((n) => n.id == id);
    return OwnNote(id: n.id, title: n.title, subject: n.subject, chapter: n.chapter);
  }

  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async => saved.add(note.id);

  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}

  final deleted = <String>[];

  @override
  Future<void> delete(String id) async {
    deleted.add(id);
    notes.removeWhere((n) => n.id == id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Like a real student's shelf: old notes have a subject but no chapter;
/// «سقوط آزاد» is a topic only named so far.
List<OwnNote> notes() => [
      OwnNote(id: 'o1', title: 'جابه‌جایی و مسافت', subject: 'فیزیک', chapter: 'فصل ۱، حرکت', cardCount: 8, blockCount: 6, createdAt: '2026-12-01T10:00:00Z'),
      OwnNote(id: 'o2', title: 'حرکت با شتاب ثابت', subject: 'فیزیک', chapter: 'فصل ۱، حرکت', cardCount: 3, blockCount: 4, createdAt: '2026-12-01T10:00:01Z'),
      OwnNote(id: 'p1', title: 'سقوط آزاد', subject: 'فیزیک', chapter: 'فصل ۱، حرکت', createdAt: '2026-12-01T10:00:02Z'),
      OwnNote(id: 'o3', title: 'قانون دوم نیوتون', subject: 'فیزیک', chapter: 'فصل ۲، دینامیک', blockCount: 2, createdAt: '2026-12-02T10:00:00Z'),
      OwnNote(id: 'o4', title: 'خلاصه کل کتاب', subject: 'فیزیک', blockCount: 9),
      OwnNote(id: 'o5', title: 'اسید و باز', subject: 'شیمی', cardCount: 5, blockCount: 3),
      OwnNote(id: 'o6', title: 'تنفس یاخته‌ای', subject: 'زیست', blockCount: 3),
      OwnNote(id: 'o7', title: 'یادداشت‌های پراکنده', subject: '', blockCount: 1),
    ];

void main() {
  setUpAll(loadAppFonts);

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    debugDisableShadows = false;
    await tester.pump();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    debugDisableShadows = true;
    File('$dir/binder-$name.png').writeAsBytesSync(bytes!);
  }

  late _FakeRepo repo;

  Future<_FakeOwn> show(WidgetTester tester, {List<OwnNote>? own, List<StoreNote>? items, bool coach = false}) async {
    SharedPreferences.setMockInitialValues({'notes.binder_coach_closed': !coach});
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final fake = _FakeOwn(own ?? notes());
    repo = _FakeRepo(items ?? [bought('s1', 'سرعت متوسط، کامل', 'فیزیک')]);
    NotesStore.instance.attach(repo, own: fake);
    await tester.pumpWidget(const RepaintBoundary(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: AppTabsShell(tabs: [NotesScreen()], titles: null))),
    ));
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('old notes with a subject go straight into binders; the map shows once', (tester) async {
    await show(tester, coach: true);
    // فیزیک, شیمی, زیست and «بقیه».
    expect(find.byType(BinderBook), findsNWidgets(4));
    expect(find.text('۵ جزوه، ۱ مونده'), findsOneWidget); // physics: 4 written + 1 bought, 1 named
    expect(find.text('ساختار این بخش این‌طوریه'), findsOneWidget);
    await shoot(tester, 'shelf');
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('ساختار این بخش این‌طوریه'), findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('notes.binder_coach_closed'), isTrue);
  });

  testWidgets('no note has a subject: the shelf stays as it was', (tester) async {
    await show(tester, own: [OwnNote(id: 'o7', title: 'یادداشت‌ها', subject: '', blockCount: 1)], items: []);
    expect(find.byType(BinderBook), findsNothing);
    expect(find.text('یادداشت‌ها'), findsWidgets);
  });

  testWidgets('a binder is the student\'s table of contents, gaps faded', (tester) async {
    await show(tester);
    await tester.tap(find.text('فیزیک').first);
    await tester.pumpAndSettle();
    expect(find.text('دفتر فیزیک'), findsOneWidget);
    expect(find.text('فصل ۱، حرکت'), findsOneWidget);
    expect(find.text('۲ از ۳ نوشته شده'), findsOneWidget);
    // No «next» card: the faded row has its own «نوشتن».
    expect(find.textContaining('بعدی'), findsNothing);
    expect(find.text('نوشتن'), findsOneWidget);
    // Notes without a chapter sit on top, with no heading.
    expect(find.text('بدون فصل'), findsNothing);
    expect(find.byKey(const ValueKey('new-chapter')), findsOneWidget);
    expect(find.byKey(const ValueKey('chapter-more-فصل ۱، حرکت')), findsOneWidget);
    await shoot(tester, 'page');
  });

  testWidgets('«موضوع به این فصل»: one line per topic, each an empty note', (tester) async {
    final own = await show(tester, items: []);
    await tester.tap(find.text('فیزیک').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chapter-more-فصل ۱، حرکت')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('موضوع تازه به این فصل'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'نمودار مکان–زمان');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'حرکت دوبعدی');
    await tester.pumpAndSettle();
    expect(find.text('بساز، ۲ موضوع'), findsOneWidget);
    await tester.tap(find.text('بساز، ۲ موضوع'));
    await tester.pumpAndSettle();
    expect([for (final n in own.created) (n.subject, n.chapter, n.title, n.blocks.length)], [
      ('فیزیک', 'فصل ۱، حرکت', 'نمودار مکان–زمان', 0),
      ('فیزیک', 'فصل ۱، حرکت', 'حرکت دوبعدی', 0),
    ]);
    // Back on the page, faded.
    expect(find.text('حرکت دوبعدی'), findsOneWidget);
    expect(find.text('۲ از ۵ نوشته شده'), findsOneWidget);
  });

  testWidgets('«فصل جدید»: its name and its topics', (tester) async {
    final own = await show(tester, items: []);
    await tester.tap(find.text('فیزیک').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-chapter')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'نوسان و موج');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'حرکت نوسانی ساده');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(2), 'آونگ ساده');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(3), 'موج عرضی و طولی');
    await tester.pumpAndSettle();
    await shoot(tester, 'chapter');
    await tester.tap(find.text('بساز، ۳ موضوع'));
    await tester.pumpAndSettle();
    expect(own.created.map((n) => n.chapter).toSet(), {'نوسان و موج'});
    expect(own.created.map((n) => n.title), ['حرکت نوسانی ساده', 'آونگ ساده', 'موج عرضی و طولی']);
  });

  testWidgets('new note from the shelf: one page, the last place already chosen', (tester) async {
    final own = await show(tester, own: [
      for (final n in notes())
        OwnNote(
            id: n.id, title: n.title, subject: n.subject, chapter: n.chapter, cardCount: n.cardCount, blockCount: n.blockCount, createdAt: n.createdAt,
            updatedAt: const {'o1': '2026-12-20T10:00:00Z', 'o5': '2026-12-19T10:00:00Z'}[n.id] ?? '2026-12-01T10:00:00Z'),
    ]);
    await tester.tap(find.text('جزوه جدید').first);
    await tester.pumpAndSettle();
    expect(find.text('جزوهٔ تازه'), findsOneWidget);
    expect(find.text('فیزیک، فصل ۱، حرکت'), findsOneWidget);
    expect(find.text('جای دیگر…'), findsOneWidget);
    // The topic already named in that place is offered.
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('سقوط آزاد')), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'حرکت پرتابی');
    await tester.pumpAndSettle();
    await shoot(tester, 'new-note');
    await tester.tap(find.text('شروع نوشتن'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final n = own.created.single;
    expect([n.subject, n.chapter, n.title], ['فیزیک', 'فصل ۱، حرکت', 'حرکت پرتابی']);
    expect(n.blocks, isNotEmpty); // written now: it starts with the starter blocks
  });

  testWidgets('new note: a name already there opens that note instead of a copy', (tester) async {
    final own = await show(tester);
    await tester.tap(find.text('فیزیک').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-note')));
    await tester.pumpAndSettle();
    // Inside a binder the chips are its chapters.
    expect(find.text('فصل دیگر…'), findsOneWidget);
    await tester.tap(find.text('فصل دیگر…'));
    await tester.pumpAndSettle();
    expect(find.text('کدام فصل از فیزیک؟'), findsOneWidget);
    await tester.tap(find.text('فصل ۲، دینامیک').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'قانون دوم  نیوتون');
    await tester.pumpAndSettle();
    expect(find.text('باز کردن جزوه'), findsOneWidget);
    expect(own.created, isEmpty);
  });

  testWidgets('a new binder and chapter behind «جای دیگر…»; the typed name stays', (tester) async {
    final own = await show(tester);
    await tester.tap(find.text('جزوه جدید').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'زاویه‌های محاطی');
    await tester.pumpAndSettle();
    await tester.tap(find.text('جای دیگر…'));
    await tester.pumpAndSettle();
    await shoot(tester, 'other-place');
    await tester.tap(find.text('دفتر تازه…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'هندسه');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ادامه'));
    await tester.pumpAndSettle();
    // A new binder has no chapters yet: the box is open already.
    await tester.enterText(find.byType(TextField).last, 'دایره');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ادامه'));
    await tester.pumpAndSettle();
    expect(find.text('هندسه، دایره'), findsOneWidget);
    await tester.tap(find.text('شروع نوشتن'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final n = own.created.single;
    expect([n.subject, n.chapter, n.title], ['هندسه', 'دایره', 'زاویه‌های محاطی']);
  });

  testWidgets('a topic only named opens ready to write, and stays unwritten when left alone', (tester) async {
    final own = await show(tester);
    await tester.tap(find.text('فیزیک').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('نوشتن'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('در حال نوشتن'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    await shoot(tester, 'write');
    await tester.tap(find.byKey(const ValueKey('own-done')));
    await tester.pumpAndSettle();
    expect(own.saved, isEmpty);
  });

  testWidgets('a binder reviews its own cards of today together', (tester) async {
    await show(tester);
    NotesStore.instance.set(const ReviewBox(dueToday: 12, total: 20, levels: [20, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: [
      ReviewBoxNote(noteId: 'o1', title: 'جابه‌جایی و مسافت', total: 8, due: 4),
      ReviewBoxNote(noteId: 'o2', title: 'حرکت با شتاب ثابت', total: 3, due: 3),
      ReviewBoxNote(noteId: 'o5', title: 'اسید و باز', total: 5, due: 5),
    ]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('فیزیک').first);
    await tester.pumpAndSettle();
    expect(find.text('۷ کارت برای مرور امروز'), findsOneWidget);
    expect(find.text('فقط از همین دفتر، حدود ۲ دقیقه'), findsOneWidget);
    expect(find.text('۴ کارت امروز'), findsOneWidget);
    await shoot(tester, 'review');
    await tester.tap(find.byKey(const ValueKey('binder-review')));
    await tester.pumpAndSettle();
    expect(repo.asked, ['o1', 'o2']);
    expect(find.text('سؤال o۱'), findsOneWidget);
    expect(find.text('۱ از ۲'), findsOneWidget);
    NotesStore.instance.set(ReviewBox.empty);
  });

  testWidgets('«درس و فصل» moves a note to another binder', (tester) async {
    final own = await show(tester);
    await tester.ensureVisible(find.text('بقیه').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('بقیه').first);
    await tester.pumpAndSettle();
    await tester.longPress(find.text('یادداشت‌های پراکنده'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('درس و فصل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شیمی').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'اسیدها');
    await tester.pumpAndSettle();
    await shoot(tester, 'move');
    await tester.tap(find.text('ذخیره'));
    await tester.pumpAndSettle();
    expect(own.placed.single, ('o7', 'شیمی', 'اسیدها'));
  });

  testWidgets('long press on a binder: rename moves all its notes', (tester) async {
    final own = await show(tester, items: []);
    await tester.longPress(find.text('فیزیک').first);
    await tester.pumpAndSettle();
    expect(find.text('تغییر اسم دفتر'), findsOneWidget);
    expect(find.text('پاک کردن دفتر'), findsOneWidget);
    await shoot(tester, 'binder-actions');
    await tester.tap(find.text('تغییر اسم دفتر'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'فیزیک ۳');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذخیره'));
    await tester.pumpAndSettle();
    expect(own.placed.map((p) => p.$1), ['o1', 'o2', 'p1', 'o3', 'o4']);
    expect(own.placed.every((p) => p.$2 == 'فیزیک ۳'), isTrue);
    // Chapters stay as they were.
    expect(own.placed.first.$3, 'فصل ۱، حرکت');
    expect(find.text('فیزیک ۳'), findsWidgets);
  });

  testWidgets('long press on a binder: delete hides it with undo, then deletes', (tester) async {
    final own = await show(tester, items: []);
    await tester.longPress(find.text('شیمی').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاک کردن دفتر'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('دفتر شیمی پاک شد'), findsOneWidget);
    expect(find.byType(BinderBook), findsNWidgets(3));
    await tester.tap(find.text('برگرداندن'));
    await tester.pumpAndSettle();
    expect(find.byType(BinderBook), findsNWidgets(4));
    await tester.pump(const Duration(seconds: 6));
    expect(own.deleted, isEmpty);

    await tester.longPress(find.text('شیمی').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاک کردن دفتر'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(own.deleted, ['o5']);
  });

  testWidgets('deleting the only binder shows one undo, not one per topic', (tester) async {
    await show(tester, items: [], own: [
      OwnNote(id: 'a', title: 'یک', subject: 'فیزیک', blockCount: 2),
      OwnNote(id: 'b', title: 'دو', subject: 'فیزیک'),
      OwnNote(id: 'c', title: 'سه', subject: 'فیزیک'),
      OwnNote(id: 'd', title: 'پراکنده', subject: '', blockCount: 1),
    ]);
    await tester.longPress(find.text('فیزیک').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاک کردن دفتر'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('دفتر فیزیک پاک شد'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^برگرداندن')), findsNothing);
    expect(find.text('برگرداندن'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('a binder holding bought notes only can\'t be renamed or deleted', (tester) async {
    await show(tester, own: [OwnNote(id: 'o1', title: 'x', subject: 'فیزیک')], items: [bought('s1', 'جزوه آماده', 'زیست')]);
    await tester.longPress(find.text('زیست').first);
    await tester.pumpAndSettle();
    expect(find.text('تغییر اسم دفتر'), findsNothing);
    expect(find.textContaining('جزوه‌های آماده جاشون ثابته'), findsOneWidget);
  });

  Future<void> openPhysics(WidgetTester tester) async {
    await tester.tap(find.text('فیزیک').first);
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String chapter, String action) async {
    await tester.tap(find.byKey(ValueKey('chapter-more-$chapter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
  }

  testWidgets('chapter ⋯: a name another chapter has merges the two', (tester) async {
    final own = await show(tester, items: []);
    await openPhysics(tester);
    await menu(tester, 'فصل ۲، دینامیک', 'تغییر اسم فصل');
    await tester.enterText(find.byKey(const ValueKey('chapter-name')), 'فصل 1،  حرکت');
    await tester.pumpAndSettle();
    await shoot(tester, 'rename-merge');
    await tester.tap(find.text('یکی‌شون کن'));
    await tester.pumpAndSettle();
    // It takes the other chapter's name as it was written.
    expect(own.placed, [('o3', 'فیزیک', 'فصل ۱، حرکت')]);
    expect(find.byKey(const ValueKey('chapter-more-فصل ۲، دینامیک')), findsNothing);
    expect(find.text('قانون دوم نیوتون'), findsOneWidget);
  });

  testWidgets('chapter ⋯: a plain rename saves', (tester) async {
    final own = await show(tester, items: []);
    await openPhysics(tester);
    await menu(tester, 'فصل ۲، دینامیک', 'تغییر اسم فصل');
    expect(find.text('یکی‌شون کن'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('chapter-name')), 'فصل ۲، نیرو');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذخیره'));
    await tester.pumpAndSettle();
    expect(own.placed, [('o3', 'فیزیک', 'فصل ۲، نیرو')]);
    expect(find.byKey(const ValueKey('chapter-more-فصل ۲، نیرو')), findsOneWidget);
  });

  testWidgets('chapter ⋯: moving down sends the new order and the page follows', (tester) async {
    final own = await show(tester, items: []);
    await openPhysics(tester);
    await tester.tap(find.byKey(const ValueKey('chapter-more-فصل ۱، حرکت')));
    await tester.pumpAndSettle();
    await shoot(tester, 'chapter-menu');
    // The first chapter cannot go up.
    expect(tester.widget<GestureDetector>(find.byKey(const ValueKey('chapter-up'))).onTap, isNull);
    await tester.tap(find.byKey(const ValueKey('chapter-down')));
    await tester.pumpAndSettle();
    expect(own.orders, [
      ['فصل ۲، دینامیک', 'فصل ۱، حرکت']
    ]);
    final y = (String c) => tester.getTopLeft(find.byKey(ValueKey('chapter-more-$c'))).dy;
    expect(y('فصل ۲، دینامیک'), lessThan(y('فصل ۱، حرکت')));
  });

  testWidgets('chapter ⋯: delete takes its notes, with one undo', (tester) async {
    final own = await show(tester, items: []);
    await openPhysics(tester);
    await tester.tap(find.byKey(const ValueKey('chapter-more-فصل ۲، دینامیک')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاک کردن فصل'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('فصل «فصل ۲، دینامیک» پاک شد'), findsOneWidget);
    expect(find.text('قانون دوم نیوتون'), findsNothing);
    await tester.tap(find.text('برگرداندن'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    expect(own.deleted, isEmpty);
    expect(find.text('قانون دوم نیوتون'), findsOneWidget);

    // Without undo, the notes go.
    await tester.tap(find.byKey(const ValueKey('chapter-more-فصل ۲، دینامیک')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاک کردن فصل'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(own.deleted, ['o3']);
  });

  testWidgets('the note read last: an orange dot on its binder and its row', (tester) async {
    SharedPreferences.setMockInitialValues({});
    ReadingSpots.instance.reset();
    await show(tester, items: []);
    ReadingSpots.instance.opened('o2');
    await tester.pumpAndSettle();
    final physics = find.byKey(const ValueKey('binder-${'فیزیک'}'));
    expect(find.descendant(of: find.byType(BinderBook), matching: find.byType(ReadDot)), findsOneWidget);
    expect(find.descendant(of: physics, matching: find.byType(ReadDot)), findsOneWidget);
    await openPhysics(tester);
    final row = find.ancestor(of: find.text('حرکت با شتاب ثابت'), matching: find.byType(GestureDetector)).first;
    expect(find.descendant(of: row, matching: find.byType(ReadDot)), findsOneWidget);
    expect(find.byType(ReadDot), findsOneWidget);
    await shoot(tester, 'read-dot');
  });
}
