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
import 'package:simo_learn/presentation/screens/notes/binder_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';

import '../tasks/support/app_fonts.dart';

/// Binders: own and bought notes filed in the curriculum tree sit in one
/// binder per subject; a binder lists chapters and topics; new notes pick
/// their place.

CurriculumNode n(String id, String title, [String? parent]) => CurriculumNode(id: id, title: title, parentId: parent);

final kTree = [
  n('t', 'تجربی'),
  n('t12', 'دوازدهم', 't'),
  n('phy', 'فیزیک ۳', 't12'),
  n('ch1', 'حرکت بر خط راست', 'phy'),
  n('tp1', 'جابه‌جایی و مسافت', 'ch1'),
  n('tp2', 'سرعت متوسط', 'ch1'),
  n('tp3', 'شتاب ثابت', 'ch1'),
  n('tp4', 'سقوط آزاد', 'ch1'),
  n('tp5', 'نمودارهای حرکت', 'ch1'),
  n('ch2', 'دینامیک', 'phy'),
  n('tp6', 'قانون‌های نیوتون', 'ch2'),
  n('tp7', 'تکانه', 'ch2'),
  n('ch3', 'نوسان و موج', 'phy'),
  n('tp8', 'حرکت هماهنگ ساده', 'ch3'),
  n('chem', 'شیمی ۳', 't12'),
  n('c1', 'مولکول‌ها در خدمت تندرستی', 'chem'),
  n('c1a', 'اسیدها و بازها', 'c1'),
  n('bio', 'زیست ۳', 't12'),
  n('b1', 'مولکول‌های اطلاعاتی', 'bio'),
  n('b1a', 'DNA', 'b1'),
];

StoreNote bought(String id, String title, String? node) => StoreNote(
      id: id,
      code: id,
      title: title,
      subject: 'فیزیک',
      grade: 12,
      priceToman: 0,
      sectionCount: 4,
      questionCount: 10,
      cardCount: 8,
      owned: true,
      nodeId: node,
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
  Future<List<CurriculumNode>> tree() async => kTree;

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeOwn implements OwnNotesRepository {
  _FakeOwn(this.notes);
  final List<OwnNote> notes;
  final created = <OwnNote>[];
  final moved = <(String, String?, String?)>[];

  @override
  Future<List<OwnNote>> list() async => [
        for (final n in notes) OwnNote(id: n.id, title: n.title, subject: n.subject, cover: n.cover, cardCount: n.cardCount, nodeId: n.nodeId),
      ];

  @override
  Future<OwnNote> create({required String title, String subject = '', String cover = '', List<OwnBlock> blocks = const [], String? nodeId}) async {
    final note = OwnNote(id: 'new${created.length}', title: title, subject: subject, cover: cover, nodeId: nodeId, blocks: [...blocks]);
    created.add(note);
    return note;
  }

  @override
  Future<void> setNode(String id, String? nodeId, {String? subject}) async {
    moved.add((id, nodeId, subject));
    notes.firstWhere((n) => n.id == id).nodeId = nodeId;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<OwnNote> filedNotes() => [
      OwnNote(id: 'o1', title: 'جابه‌جایی و مسافت', subject: 'فیزیک ۳', cover: 'preset:grid', cardCount: 8, nodeId: 'tp1'),
      OwnNote(id: 'o2', title: 'حرکت با شتاب ثابت', subject: 'فیزیک ۳', cover: 'preset:sun', cardCount: 3, nodeId: 'tp3'),
      OwnNote(id: 'o3', title: 'قانون دوم نیوتون', subject: 'فیزیک ۳', cover: 'preset:waves', nodeId: 'tp6'),
      OwnNote(id: 'o4', title: 'اسید و باز', subject: 'شیمی ۳', cover: 'preset:dots', cardCount: 5, nodeId: 'c1a'),
      OwnNote(id: 'o5', title: 'رونویسی', subject: 'زیست', cover: 'preset:stars', nodeId: 'b1a'),
      OwnNote(id: 'o6', title: 'لغت‌های درس ۳', subject: 'عربی', cover: 'preset:moon'),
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

  Future<_FakeOwn> show(WidgetTester tester, {List<OwnNote>? own, List<StoreNote>? items}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final fake = _FakeOwn(own ?? filedNotes());
    NotesStore.instance.attach(_FakeRepo(items ?? [bought('s1', 'سرعت متوسط، کامل', 'tp2')]), own: fake);
    await tester.pumpWidget(const RepaintBoundary(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: AppTabsShell(tabs: [NotesScreen()], titles: null))),
    ));
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('the shelf shows one binder per subject, then the rest', (tester) async {
    await show(tester);
    expect(find.byType(BinderBook), findsNWidgets(4));
    expect(find.text('۴ جزوه، ۲ فصل'), findsOneWidget); // physics: 3 own + 1 bought
    await shoot(tester, 'shelf');
  });

  testWidgets('nothing filed: the shelf stays as it was', (tester) async {
    await show(tester, own: [OwnNote(id: 'o6', title: 'لغت‌های درس ۳', subject: 'عربی')], items: []);
    expect(find.byType(BinderBook), findsNothing);
    expect(find.text('لغت‌های درس ۳'), findsWidgets);
  });

  testWidgets('a binder lists chapters and topics; an empty topic starts a note there', (tester) async {
    final own = await show(tester);
    await tester.tap(find.text('فیزیک ۳').first);
    await tester.pumpAndSettle();
    expect(find.text('دفتر فیزیک ۳'), findsOneWidget);
    expect(find.text('حرکت بر خط راست'), findsOneWidget);
    expect(find.text('۳ از ۵'), findsOneWidget);
    expect(find.text('سقوط آزاد'), findsOneWidget);
    expect(find.text('۴ مبحث از ۸ مبحث کتاب'), findsOneWidget);
    await shoot(tester, 'page');

    await tester.tap(find.text('بنویس').first);
    await tester.pumpAndSettle();
    expect(find.text('کدوم مبحث؟'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'سقوط آزاد'), findsOneWidget);
    await shoot(tester, 'new');

    await tester.tap(find.text('بسازش'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(own.created.single.nodeId, 'tp4');
    expect(own.created.single.subject, 'فیزیک ۳');
    expect(own.created.single.title, 'سقوط آزاد');
  });

  testWidgets('a new note from the shelf starts in the last subject, the topic names it', (tester) async {
    final own = await show(tester);
    await tester.tap(find.text('جزوه جدید').first);
    await tester.pumpAndSettle();
    expect(find.text('کدوم فصل؟'), findsOneWidget);
    await tester.tap(find.textContaining('دینامیک'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تکانه'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'تکانه'), findsOneWidget);
    await shoot(tester, 'pick');
    // A name typed by the student stays when the topic changes.
    await tester.enterText(find.byType(TextField), 'تکانه و ضربه');
    await tester.tap(find.text('قانون‌های نیوتون'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'تکانه و ضربه'), findsOneWidget);
    await tester.tap(find.text('بسازش'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(own.created.single.nodeId, 'tp6');
    expect(own.created.single.title, 'تکانه و ضربه');
  });

  testWidgets('a loose note moves into a binder', (tester) async {
    final own = await show(tester);
    await tester.tap(find.text('بقیه').first);
    await tester.pumpAndSettle();
    await tester.longPress(find.text('لغت‌های درس ۳'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بذارش تو دفتر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شیمی ۳'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('مولکول‌ها'));
    await tester.pumpAndSettle();
    await shoot(tester, 'move');
    await tester.tap(find.text('بذارش اینجا'));
    await tester.pumpAndSettle();
    expect(own.moved.single, ('o6', 'c1', 'شیمی ۳'));
  });
}
