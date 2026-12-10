import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';

import '../tasks/support/app_fonts.dart';

/// A binder note: one store note holding whole chapters, each with its
/// topics. Its page groups the topics under their chapters.

Map<String, dynamic> _note({bool owned = false}) => {
      'id': 'b1',
      'code': 'N-b1',
      'kind': 'NOTE',
      'title': 'فیزیک دوازدهم، کل کتاب',
      'subject': 'فیزیک',
      'grade': 12,
      'priceToman': 390000,
      'sectionCount': 5,
      'questionCount': 0,
      'cardCount': 120,
      'owned': owned,
      'author': {'id': 'a', 'displayName': 'خانم رضایی'},
    };

Map<String, dynamic> _s(String key, String title, String chapter, {bool free = false, bool read = false, bool owned = false}) =>
    {'key': key, 'title': title, 'chapter': chapter, 'free': free, 'read': read, 'locked': !owned && !free};

NoteDetail _binder({bool owned = false, bool chapters = true}) => NoteDetail.fromJson({
      'note': _note(owned: owned),
      'sections': [
        _s('t1', 'حرکت با سرعت ثابت', chapters ? 'فصل ۱: حرکت بر خط راست' : '', free: true, read: owned, owned: owned),
        _s('t2', 'حرکت با شتاب ثابت', chapters ? 'فصل ۱: حرکت بر خط راست' : '', owned: owned),
        _s('t3', 'سقوط آزاد', chapters ? 'فصل ۱: حرکت بر خط راست' : '', owned: owned),
        _s('t4', 'قانون‌های نیوتون', chapters ? 'فصل ۲: دینامیک' : '', owned: owned),
        _s('t5', 'تکانه', chapters ? 'فصل ۲: دینامیک' : '', owned: owned),
      ],
    });

class _FakeRepo implements NotesRepository {
  bool owned = false;
  bool chapters = true;

  @override
  Future<NoteDetail> detail(String id) async => _binder(owned: owned, chapters: chapters);

  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => [];

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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
    File('$dir/binder-$name.png').writeAsBytesSync(bytes!);
  }

  Future<void> show(WidgetTester tester, _FakeRepo repo) async {
    tester.view.physicalSize = const Size(390 * 2, 1300 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    NotesStore.instance.attach(repo);
    await tester.pumpWidget(const RepaintBoundary(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: NoteDetailScreen(noteId: 'b1'))),
    ));
    await tester.pumpAndSettle();
  }

  test('sections group by chapter, in order, numbered across chapters', () {
    final g = _binder().chapters!;
    expect(g.map((c) => c.chapter), ['فصل ۱: حرکت بر خط راست', 'فصل ۲: دینامیک']);
    expect(g.map((c) => c.sections), [
      [0, 1, 2],
      [3, 4],
    ]);
    expect(_binder(chapters: false).chapters, isNull);
    // An older server sends no chapter.
    expect(NoteSection.fromJson({'key': 'k', 'title': 't'}).chapter, '');
  });

  test('the binder query asks for chapters; the older ones do not', () {
    expect(NoteDetail.queryV3, contains('sections { key title free read locked chapter }'));
    expect(NoteDetail.queryV2, isNot(contains('chapter')));
    expect(NoteDetail.query, isNot(contains('chapter')));
  });

  testWidgets('a binder note shows its topics under chapter headings', (tester) async {
    await show(tester, _FakeRepo());
    expect(find.text('فصل ۱: حرکت بر خط راست'), findsOneWidget);
    expect(find.text('فصل ۲: دینامیک'), findsOneWidget);
    expect(find.text('۳ موضوع'), findsOneWidget);
    expect(find.text('۲ موضوع'), findsOneWidget);
    expect(find.text('تکانه'), findsOneWidget);
    expect(find.text('۵'), findsOneWidget); // numbering runs on across chapters
    // The heading comes before its topics.
    expect(tester.getTopLeft(find.text('فصل ۲: دینامیک')).dy, lessThan(tester.getTopLeft(find.text('قانون‌های نیوتون')).dy));
    expect(tester.getTopLeft(find.text('فصل ۲: دینامیک')).dy, greaterThan(tester.getTopLeft(find.text('سقوط آزاد')).dy));
    await shoot(tester, 'page');
  });

  testWidgets('a bought binder note', (tester) async {
    await show(tester, _FakeRepo()..owned = true);
    expect(find.text('فصل ۱: حرکت بر خط راست'), findsOneWidget);
    await shoot(tester, 'owned');
  });

  testWidgets('a note of one topic has no chapter headings', (tester) async {
    await show(tester, _FakeRepo()..chapters = false);
    expect(find.text('حرکت با سرعت ثابت'), findsOneWidget);
    expect(find.textContaining('موضوع'), findsNothing);
  });
}
