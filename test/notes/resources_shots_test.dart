import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/box_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/notes/store_screen.dart';

import '../tasks/support/app_fonts.dart';

StoreNote _note(String id, String title, String subject,
        {bool exam = false, bool withNote = false, int price = 89000, bool owned = true, int percent = 0, bool started = false}) =>
    StoreNote(
      id: id,
      code: id,
      title: title,
      subject: subject,
      grade: 12,
      priceToman: price,
      sectionCount: exam ? 0 : 6,
      questionCount: 20,
      cardCount: exam ? 0 : 24,
      owned: owned,
      isExam: exam,
      comesWithNote: withNote,
      author: const NoteAuthor(id: 'a', displayName: 'استاد نیک‌نام'),
      progress: exam ? null : NoteProgress(pretestDone: started, sectionsRead: percent ~/ 17, sectionCount: 6, percent: percent, boxCount: 8),
    );

class _FakeRepo implements NotesRepository {
  _FakeRepo({this.empty = false});

  final bool empty;

  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => empty
      ? []
      : exams
          ? [_note('e1', 'آزمون فصل ۵ زیست', 'زیست', exam: true, withNote: true), _note('e2', 'آزمون جامع شیمی', 'شیمی', exam: true)]
          : [
              _note('n1', 'تنفس یاخته‌ای', 'زیست', percent: 40, started: true),
              _note('n2', 'مثلثات از صفر', 'ریاضی', percent: 100, started: true),
              _note('n3', 'محلول‌ها', 'شیمی'),
              _note('n4', 'نور و آینه', 'فیزیک', percent: 15, started: true),
            ];

  @override
  Future<List<StoreNote>> store({String? subject, String? search, bool exams = false, List<NoteTag> tags = const []}) async => [
        _note('s1', 'زیست فصل ۵: از ماده به انرژی', 'زیست', owned: false),
        _note('s2', 'زیست فصل ۶: از انرژی به ماده', 'زیست', owned: false),
        _note('s3', 'مثلثات از صفر', 'ریاضی', price: 0, owned: false),
        _note('s4', 'آزمون جامع زیست ۱۲', 'زیست', exam: true, price: 25000, owned: false),
      ];

  @override
  Future<List<String>> subjects() async => ['زیست', 'شیمی', 'فیزیک', 'ریاضی'];

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeOwn implements OwnNotesRepository {
  _FakeOwn({this.empty = false});

  final bool empty;

  @override
  Future<List<OwnNote>> list() async => empty
      ? []
      : [
          OwnNote(id: 'o1', title: 'تنفس یاخته‌ای', subject: 'زیست', cover: 'preset:stars', cardCount: 6),
          OwnNote(id: 'o2', title: 'لغت‌های درس ۳', subject: 'عربی', cover: 'preset:waves'),
        ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ReviewBox _box({int due = 12, int reviewed = 0, int total = 100, int spread = 0, List<int>? levels}) => ReviewBox(
      spread: spread,
      spreadDays: spread > 0 ? 3 : 0,
      dueToday: due,
      total: total,
      levels: levels ?? (total == 0 ? const [0, 0, 0, 0, 0] : const [22, 18, 12, 10, 38]),
      streakDays: 4,
      reviewedToday: reviewed,
      forecast: const [12, 9, 14, 6, 11, 8, 4],
      notes: total == 0
          ? const []
          : [
              ReviewBoxNote(
                  noteId: 'n1', title: 'تنفس یاخته‌ای', subject: 'زیست', cover: 'preset:blobs', total: 40, due: reviewed > 0 ? 0 : 5,
                  reviewedToday: reviewed > 0 ? 5 : 0, levels: const [11, 6, 5, 4, 14]),
              ReviewBoxNote(noteId: 'n2', title: 'مثلثات از صفر', subject: 'ریاضی', cover: 'preset:stripe', total: 30, due: due == 0 ? 0 : 4, levels: const [7, 6, 4, 3, 10]),
              ReviewBoxNote(noteId: 'n3', title: 'محلول‌ها', subject: 'شیمی', cover: 'preset:stars', total: 30, due: due == 0 ? 0 : 3, levels: const [4, 6, 3, 3, 14]),
            ],
    );

final _shotKey = GlobalKey();

void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => BoxArt.skipRise = true);

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    // Asset images decode off the fake clock; wait for them before the shot.
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/res-$name.png').writeAsBytesSync(bytes!);
    debugDisableShadows = true;
  }

  Future<void> show(WidgetTester tester, Widget page, {double height = 844}) async {
    tester.view.physicalSize = Size(390 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // Real soft shadows in the screenshots (tests draw them solid).
    if (const String.fromEnvironment('SHOT_DIR').isNotEmpty) debugDisableShadows = false;
    // Around the navigator, so sheets are in the shot too.
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => RepaintBoundary(key: _shotKey, child: child!),
      home: Directionality(textDirection: TextDirection.rtl, child: page),
    ));
    await tester.pumpAndSettle();
  }

  for (final (name, box, empty) in [
    ('home', _box(), false),
    ('home-midway', _box(due: 7, reviewed: 5), false),
    ('home-done', _box(due: 0, reviewed: 12), false),
    ('home-many', _box(due: 84), false),
    ('home-spread', _box(due: 16, spread: 18), false),
    ('home-rest', _box(due: 0, reviewed: 0), false),
    ('home-empty', _box(due: 0, total: 0), true),
  ]) {
    testWidgets('resources: $name', (tester) async {
      NotesStore.instance.attach(_FakeRepo(empty: empty), own: _FakeOwn(empty: empty));
      NotesStore.instance.set(box);
      await show(tester, const AppTabsShell(tabs: [NotesScreen()], titles: null), height: 1100);
      // With cards due today the backpack opens on «فلش‌کارت‌ها», else on the shelf.
      expect(find.text(box.dueToday > 0 ? 'دسته‌ها' : 'قفسه‌ی من'), findsWidgets);
      await shoot(tester, name);
    });
  }

  testWidgets('store', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    await show(tester, const StoreScreen(), height: 1100);
    expect(find.text('تازه رسید'), findsOneWidget);
    await shoot(tester, 'store');
  });

  testWidgets('box page', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    NotesStore.instance.set(_box());
    await show(tester, const BoxScreen(), height: 1250);
    expect(find.text('هفتهٔ پیش رو'), findsOneWidget);
    await shoot(tester, 'box');
  });

  for (final (name, box, expectText) in [
    ('box-midway', _box(due: 7, reviewed: 5), '۵ از ۱۲ کارت را مرور کردید'),
    ('box-spread', _box(due: 16, spread: 84), '۸۴ کارت از روزهای قبل مانده بود؛ آن‌ها را پخش کردیم در ۳ روز، از امروز.'),
    ('box-done', _box(due: 0, reviewed: 12), 'امروز تمام شد!'),
    ('box-rest', _box(due: 0), 'امروز استراحت'),
    ('box-empty', _box(due: 0, total: 0), 'جعبهٔ شما هنوز خالی است'),
  ]) {
    testWidgets('box page: $name', (tester) async {
      NotesStore.instance.attach(_FakeRepo());
      NotesStore.instance.set(box);
      await show(tester, const BoxScreen(), height: 1250);
      expect(find.text(expectText), findsOneWidget);
      await shoot(tester, name);
    });
  }

  testWidgets('box page: notes, learned share and button', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    NotesStore.instance.set(_box());
    await show(tester, const BoxScreen(), height: 1250);
    expect(find.text('۱۲ کارت از ۳ جزوه'), findsOneWidget);
    expect(find.text('زیست'), findsOneWidget);
    expect(find.text('۳۸ از ۱۰۰ کارت'), findsOneWidget);
    expect(find.text('۳۸٪'), findsOneWidget);
    expect(find.text('شروع مرور، ۱۲ کارت'), findsOneWidget);
    expect(find.text('حدود ۳ دقیقه'), findsOneWidget);
    expect(find.text('۵ تا'), findsOneWidget);
    // «۳۸» is said once: the share, and «N از M کارت» beside it.
    expect(find.text('یاد گرفتم'), findsOneWidget);
    expect(find.text('تازه‌ها'), findsOneWidget);
    expect(find.text('فردا'), findsOneWidget);
    expect(find.text('کارت تازه'), findsOneWidget);
    expect(find.bySemanticsLabel('تنفس یاخته‌ای، ۵ کارت امروز'), findsOneWidget);
    await shoot(tester, 'box');
  });

  testWidgets('box page: a finished note shows «تموم», the button says continue', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    NotesStore.instance.set(_box(due: 7, reviewed: 5));
    await show(tester, const BoxScreen(), height: 1250);
    expect(find.text('تمام'), findsOneWidget);
    expect(find.text('ادامه مرور، ۷ کارت'), findsOneWidget);
    await shoot(tester, 'box-midway');
  });

  testWidgets('box page: «؟» explains the box', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    NotesStore.instance.set(_box());
    await show(tester, const BoxScreen(), height: 1250);
    await tester.tap(find.bySemanticsLabel('جعبه چطور کار می‌کند؟'));
    await tester.pumpAndSettle();
    expect(find.text('یادم نبود'), findsOneWidget);
    await shoot(tester, 'box-help');
  });

  testWidgets('box page: tapping a compartment lists its notes', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    NotesStore.instance.set(_box());
    await show(tester, const BoxScreen(), height: 1250);
    await tester.tap(find.bySemanticsLabel('خانهٔ ۱: ۲۲ کارت'));
    await tester.pumpAndSettle();
    expect(find.text('خانهٔ اول'), findsOneWidget);
    expect(find.text('۱۱ کارت'), findsOneWidget);
    expect(find.text('۷ کارت'), findsOneWidget);
    await shoot(tester, 'box-compartment');
  });

  testWidgets('box page with a lot of cards', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    NotesStore.instance.set(_box(total: 17043, levels: const [1240, 386, 97, 0, 15320]));
    await show(tester, const BoxScreen(), height: 1250);
    expect(find.text('۱٫۲ هزار'), findsOneWidget);
    expect(find.text('۱۵ هزار'), findsOneWidget);
    await shoot(tester, 'box-big');
  });

  testWidgets('help sheet', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    NotesStore.instance.set(_box());
    await show(tester, const AppTabsShell(tabs: [NotesScreen()], titles: null));
    await tester.tap(find.text('؟'));
    await tester.pumpAndSettle();
    expect(find.text('فهمیدم'), findsOneWidget);
    await shoot(tester, 'help');
  });
}
