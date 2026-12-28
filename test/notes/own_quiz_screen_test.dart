import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';

import '../tasks/support/app_fonts.dart';

class _NoRepo implements NotesRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Own implements OwnNotesRepository {
  final List<String> saves = [];

  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async => saves.add(note.blocksJson());

  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}

  @override
  Future<Map<String, OwnCardState>> cardStates(String id) async => states ?? (throw Exception('old server'));

  Map<String, OwnCardState>? states;
  final today = <String>[];

  @override
  Future<void> reviewToday(String id, List<String> keys) async => today.addAll(keys);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OwnNote _note() => OwnNote(id: 'q1', title: 'حرکت؛ خلاصهٔ خودم', blocks: [
      OwnBlock(type: OwnBlockType.h2, text: 'شتاب'),
      OwnBlock(type: OwnBlockType.def, term: 'شتاب متوسط', text: 'تغییر سرعت تقسیم بر مدت زمانی که این تغییر طول کشیده.'),
      OwnBlock(type: OwnBlockType.p, text: 'اگه جهت شتاب و سرعت یکی باشه حرکت ==تندشونده== است و اگه خلاف هم باشن ==کندشونده==.'),
      OwnBlock(type: OwnBlockType.key, text: 'v = at + v0', sub: 'سرعت در حرکت با شتاب ثابت'),
      OwnBlock(type: OwnBlockType.warn, text: 'علامت منفی شتاب یعنی کندشونده نیست؛ باید با علامت سرعت مقایسه بشه.'),
    ]);

void main() {
  setUpAll(loadAppFonts);

  late _Own own;

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/quiz-$name.png').writeAsBytesSync(bytes!);
  }

  Future<void> show(WidgetTester tester, OwnNote note) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    own = _Own();
    NotesStore.instance.attach(_NoRepo(), own: own);
    NotesStore.instance.set(const ReviewBox(dueToday: 0, total: 1, levels: [1, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: []));
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => RepaintBoundary(child: child!),
      home: OwnNoteScreen(key: ValueKey(note.id), noteId: note.id, initial: note),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('cover, open, answer, then send what was forgotten to the box', (tester) async {
    final note = _note();
    await show(tester, note);
    expect(find.text('خودت رو بسنج'), findsOneWidget);
    await shoot(tester, '1-reading');

    await tester.tap(find.text('خودت رو بسنج'));
    await tester.pumpAndSettle();
    // Meaning, two highlights, formula, trap.
    expect(find.text('۰ از ۵'), findsOneWidget);
    expect(find.text('بیرون'), findsOneWidget);
    expect(find.bySemanticsLabel('ویرایش'), findsNothing);
    expect(find.bySemanticsLabel('پوشیده؛ بزن تا ببینی'), findsNWidgets(3));
    expect(find.bySemanticsLabel('جای خالی؛ بزن تا ببینی'), findsNWidgets(2));
    expect(find.textContaining('تغییر سرعت تقسیم'), findsNothing);

    // The meaning: remembered.
    await tester.tap(find.bySemanticsLabel('پوشیده؛ بزن تا ببینی').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('تغییر سرعت تقسیم'), findsOneWidget);
    await shoot(tester, '2-open');
    await tester.tap(find.text('یادم بود'));
    await tester.pumpAndSettle();
    expect(find.text('۱ از ۵'), findsOneWidget);

    // The first blank: forgot.
    await tester.tap(find.bySemanticsLabel('جای خالی؛ بزن تا ببینی').first);
    await tester.pumpAndSettle();
    expect(find.text('«تندشونده»'), findsOneWidget);
    await tester.tap(find.text('یادم نبود'));
    await tester.pumpAndSettle();
    expect(find.text('«تندشونده» یادت نبود'), findsOneWidget);

    // The formula: forgot.
    await tester.tap(find.bySemanticsLabel('پوشیده؛ بزن تا ببینی').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('یادم نبود'));
    await tester.pumpAndSettle();
    expect(find.text('۳ از ۵'), findsOneWidget);
    await shoot(tester, '3-testing');

    await tester.tap(find.text('تموم شد'));
    await tester.pumpAndSettle();
    expect(find.text('۱ از ۳ یادتان بود'), findsOneWidget);
    expect(find.text('تندشونده'), findsOneWidget);
    expect(find.text('سرعت در حرکت با شتاب ثابت'), findsWidgets);
    expect(find.text('کارت تازه'), findsNWidgets(2));
    await shoot(tester, '4-end');
    await tester.tap(find.text('افزودن ۲ کارت به مرور امروز'));
    await tester.pumpAndSettle();

    expect(find.text('خودت رو بسنج'), findsOneWidget);
    expect(find.bySemanticsLabel('ویرایش'), findsOneWidget);
    final p = note.blocks[2], key = note.blocks[3], def = note.blocks[1];
    expect(p.cards.single.kind, ReviewKind.cloze);
    expect(p.cards.single.cloze.firstWhere((c) => c.blank).text, 'تندشونده');
    expect(key.cards.single.front, 'سرعت در حرکت با شتاب ثابت چیه؟');
    expect(def.cards, isEmpty); // remembered: no card
    await tester.pump(const Duration(seconds: 2));
    expect(own.saves, isNotEmpty);
  });

  testWidgets('a missed part whose card is asked later comes back to today', (tester) async {
    final note = _note();
    final key = note.blocks[3];
    key.cards = makeCards(key, formatByKey(key.type, 'name')!);
    final id = key.cards.single.id;
    await show(tester, note);
    own.states = {id: const OwnCardState(level: 4)};
    await tester.tap(find.text('خودت رو بسنج'));
    await tester.pumpAndSettle();
    for (final label in ['پوشیده؛ بزن تا ببینی', 'جای خالی؛ بزن تا ببینی', 'پوشیده؛ بزن تا ببینی']) {
      await tester.tap(find.bySemanticsLabel(label).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('یادم نبود'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('تموم شد'));
    await tester.pumpAndSettle();
    expect(find.text('مرور از امروز'), findsOneWidget);
    expect(find.text('کارتش نوبت امروز نیست'), findsOneWidget);
    await shoot(tester, '5-back-to-today');
    await tester.tap(find.text('افزودن ۳ کارت به مرور امروز'));
    await tester.pumpAndSettle();
    expect(own.today, [id]);
    expect(key.cards.single.id, id, reason: 'the same card, not a second one');
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('«بیرون» leaves without a sheet; a note with nothing to cover has no button', (tester) async {
    await show(tester, _note());
    await tester.tap(find.text('خودت رو بسنج'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بیرون'));
    await tester.pumpAndSettle();
    expect(find.text('خودت رو بسنج'), findsOneWidget);
    expect(find.textContaining('تغییر سرعت تقسیم'), findsOneWidget);

    await show(tester, OwnNote(id: 'q2', title: 'ساده', blocks: [OwnBlock(type: OwnBlockType.p, text: 'فقط یه متن ساده')]));
    expect(find.text('خودت رو بسنج'), findsNothing);
  });
}
