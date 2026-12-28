import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/notes_search_screen.dart';

import '../tasks/support/app_fonts.dart';

const _bought = StoreNote(
    id: 'b1', code: 'N-1', title: 'فیزیک ۱۲ الگو', subject: 'فیزیک', grade: 12, priceToman: 0, sectionCount: 2, questionCount: 0, cardCount: 1, owned: true);

class _Repo implements NotesRepository {
  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => exams ? const [] : const [_bought];

  @override
  Future<NoteDetail> detail(String id) async => const NoteDetail(
        note: _bought,
        sections: [
          NoteSection(key: 's1', title: 'حرکت با شتاب ثابت', free: false, read: true, locked: false),
          NoteSection(key: 's2', title: 'سقوط آزاد', free: false, read: false, locked: false),
        ],
        pretestCount: 0,
        examCount: 0,
        examMinutes: 0,
        practiceCount: 0,
        hasRecap: false,
      );

  @override
  Future<List<ReviewItem>> reviewCards({String? noteId}) async => const [
        ReviewItem(
            id: 'c1', noteId: 'b1', noteTitle: 'فیزیک ۱۲ الگو', source: ReviewSource.card, front: 'یکای شتاب در SI چیه؟', back: 'متر بر مجذور ثانیه', level: 1, intervals: []),
        ReviewItem(
            id: 'c2', noteId: 'o1', noteTitle: 'حرکت؛ خلاصهٔ خودم', source: ReviewSource.card, front: 'شتاب متوسط یعنی چی؟', back: '…', level: 1, intervals: [], ownNote: true),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _ownNote = OwnNote(id: 'o1', title: 'حرکت؛ خلاصهٔ خودم', updatedAt: 't1', blocks: [
  OwnBlock(id: 'h', type: OwnBlockType.h2, text: 'شتاب'),
  OwnBlock(id: 'd', type: OwnBlockType.def, term: 'شتاب متوسط', text: 'تغییر سرعت تقسیم بر مدت زمان آن تغییر.'),
  OwnBlock(id: 'p', type: OwnBlockType.p, text: 'اگه جهت شتاب و سرعت یکی باشه، حرکت ==تندشونده== است.'),
]);

class _Own implements OwnNotesRepository {
  @override
  Future<List<OwnNote>> list() async => [OwnNote(id: 'o1', title: _ownNote.title, updatedAt: 't1')];

  @override
  Future<OwnNote> open(String id) async => _ownNote;

  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}

  @override
  Future<Map<String, OwnCardState>> cardStates(String id) async => throw Exception('old');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadAppFonts);

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/search-$name.png').writeAsBytesSync(bytes!);
  }

  testWidgets('own blocks, bought sections and box cards; a result opens where it is', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    NotesStore.instance.attach(_Repo(), own: _Own());
    NotesStore.instance.set(const ReviewBox(dueToday: 0, total: 1, levels: [1, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: []));
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => RepaintBoundary(child: child!),
      home: const Scaffold(body: Center(child: SizedBox(width: 340, child: NotesSearchBar()))),
    ));
    await tester.tap(find.text('جست‌وجو در جزوه‌ها و کارت‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('دنبال چه می‌گردید؟'), findsOneWidget);
    await shoot(tester, '1-empty');

    await tester.enterText(find.byType(TextField), 'شتاب');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    // Own: heading, definition, paragraph (and the title? no); bought: one section; cards: one (the own card is left out).
    expect(find.text('همه ۵'), findsOneWidget);
    expect(find.text('جزوه‌ها ۴'), findsOneWidget);
    expect(find.text('خریدهای من ۱'), findsOneWidget);
    await shoot(tester, '2-results');

    await tester.tap(find.text('خریدهای من ۱'));
    await tester.pumpAndSettle();
    expect(find.textContaining('مجذور'), findsOneWidget);
    expect(find.textContaining('تندشونده'), findsNothing);
    expect(find.text('مرور همین ۱ کارت'), findsOneWidget);
    await tester.tap(find.textContaining('مجذور'));
    await tester.pumpAndSettle();
    expect(find.text('رفتن به درسش'), findsOneWidget);
    expect(find.text('متر بر مجذور ثانیه'), findsWidgets);
    await shoot(tester, '3-card');
    Navigator.of(tester.element(find.text('رفتن به درسش'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('خریدهای من ۱')); // back to all
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'تندشونده');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('سرعت یکی باشه'));
    await tester.pumpAndSettle();
    // The own note opens at that block.
    expect(find.text('خودت رو بسنج'), findsOneWidget);
    expect(find.textContaining('اگه جهت شتاب'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('برگشت').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'زیست سلولی');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('چیزی پیدا نشد'), findsOneWidget);
  });
}
