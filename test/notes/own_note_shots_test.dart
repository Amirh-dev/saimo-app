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
import 'package:simo_learn/presentation/screens/notes/own/own_block_view.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart';

import '../tasks/support/app_fonts.dart';

OwnNote _filled() {
  final def = OwnBlock(type: OwnBlockType.def, term: 'تنفس یاخته‌ای', text: 'یعنی شکستن گلوکز و ساختن **ATP**؛ با اکسیژن یا بدون اکسیژن.');
  def.cards = makeCards(def, formatsFor(def.type).first);
  final steps = OwnBlock(type: OwnBlockType.steps, items: ['**گلیکولیز:** تو سیتوپلاسم، بدون اکسیژن.', '**کربس:** تو بستره میتوکندری.', '**زنجیره الکترون:** بیشترین ATP اینجاست.']);
  final key = OwnBlock(type: OwnBlockType.key, text: 'گلوکز ← ۲ پیرووات + ۲ ATP', sub: 'خروجی خالص گلیکولیز');
  key.cards = makeCards(key, formatsFor(key.type).first, picks: ['پیرووات']);
  final blocks = [
    OwnBlock(type: OwnBlockType.p, text: 'خلاصه خودم برای امتحان دی؛ فقط چیزایی که معلم گفت مهمه.'),
    def,
    OwnBlock(type: OwnBlockType.h2, text: 'سه مرحله اصلی'),
    steps,
    key,
    OwnBlock(type: OwnBlockType.warn, text: 'ATP «خالص» گلیکولیز ۲ تاست، نه ۴.'),
    OwnBlock(type: OwnBlockType.compare, cols: [OwnCol(title: 'هوازی', text: '۳۰ ATP، با اکسیژن'), OwnCol(title: 'بی‌هوازی', text: '۲ ATP، بدون اکسیژن')]),
    OwnBlock(type: OwnBlockType.summary, items: ['گلیکولیز تو سیتوپلاسمه', 'کربس تو میتوکندریه']),
  ];
  steps.cards = makeCards(steps, formatsFor(steps.type).first, heading: 'سه مرحله اصلی');
  return OwnNote(id: 'n1', title: 'تنفس یاخته‌ای', subject: 'زیست', cover: 'preset:stars', blocks: blocks);
}

class _NoRepo implements NotesRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Own implements OwnNotesRepository {
  @override
  Future<List<OwnNote>> list() async => [
        OwnNote(id: 'o1', title: 'زیست ۳، فصل ۵', cover: 'preset:stars', blockCount: 12),
        OwnNote(id: 'o2', title: 'جمع‌بندی شب امتحان', cover: 'preset:waves', blockCount: 4),
      ];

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
    File('$dir/own-$name.png').writeAsBytesSync(bytes!);
    debugDisableShadows = true;
  }

  Future<void> show(WidgetTester tester, OwnNote note, {bool editing = false}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    if (const String.fromEnvironment('SHOT_DIR').isNotEmpty) debugDisableShadows = false;
    NotesStore.instance.set(const ReviewBox(
      dueToday: 3,
      total: 12,
      levels: [4, 3, 2, 1, 2],
      streakDays: 2,
      reviewedToday: 0,
      notes: [ReviewBoxNote(noteId: 'n1', title: 'تنفس یاخته‌ای', total: 6, due: 3)],
    ));
    await tester.pumpWidget(MaterialApp(builder: (context, child) => RepaintBoundary(child: child), home: OwnNoteScreen(noteId: note.id, initial: note, startEditing: editing)));
    await tester.pumpAndSettle();
  }

  testWidgets('a new note is only a title and one text block', (tester) async {
    await show(tester, OwnNote(id: 'n0', title: '', blocks: starterBlocks()), editing: true);
    expect(find.byType(OwnBlockView), findsOneWidget);
    expect(find.text('نمونه'), findsNothing);
    expect(find.text('عنوان'), findsOneWidget);
    expect(find.text('متن'), findsOneWidget);
    await shoot(tester, 'new');
  });

  testWidgets('a block can be deleted from the keyboard bar, and brought back', (tester) async {
    final note = _filled();
    await show(tester, note, editing: true);
    final before = note.blocks.length;
    // Tap straight into the text, like anyone would.
    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();
    await shoot(tester, 'typing');
    await tester.tap(find.bySemanticsLabel('پاک کردن این بلاک'));
    await tester.pumpAndSettle();
    expect(note.blocks.length, before - 1);
    expect(find.text('برگردون'), findsOneWidget);
    await tester.tap(find.text('برگردون'));
    await tester.pumpAndSettle();
    expect(note.blocks.length, before);
  });

  testWidgets('reading a note', (tester) async {
    await show(tester, _filled());
    expect(find.text('ویرایش'), findsOneWidget);
    expect(find.textContaining('کارت'), findsWidgets);
    await shoot(tester, 'read');
  });

  testWidgets('editing: a selected block gets its tools at the bottom', (tester) async {
    await show(tester, _filled(), editing: true);
    await tester.tap(find.byIcon(Icons.drag_indicator_rounded).at(1), warnIfMissed: false);
    await tester.pumpAndSettle();
    // Tap the definition block's frame.
    await tester.tapAt(tester.getTopRight(find.text('تعریف').first) + const Offset(-20, -4));
    await tester.pumpAndSettle();
    expect(find.text('پاک'), findsOneWidget);
    await shoot(tester, 'selected');
    await tester.tap(find.text('کارت').last);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('واژه بعد معنی'), findsOneWidget);
    await shoot(tester, 'formats');
    await tester.tap(find.text('بزن تا برگرده'));
    await tester.pumpAndSettle();
    await shoot(tester, 'formats-flipped');
  });

  testWidgets('no floating button; «بیشتر…» after the last block opens every type', (tester) async {
    await show(tester, _filled(), editing: true);
    expect(find.text('بلاک تازه'), findsNothing);
    await tester.scrollUntilVisible(find.text('بنویس…'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await shoot(tester, 'end-row');
    await tester.tap(find.text('بیشتر…'));
    await tester.pumpAndSettle();
    expect(find.text('چی اضافه کنم؟'), findsOneWidget);
    await shoot(tester, 'add');
  });

  testWidgets('«بنویس…» adds a text block at the end, ready to type', (tester) async {
    final note = _filled();
    await show(tester, note, editing: true);
    final before = note.blocks.length;
    await tester.scrollUntilVisible(find.text('بنویس…'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('بنویس…'));
    await tester.pumpAndSettle();
    expect(note.blocks.length, before + 1);
    expect(note.blocks.last.type, OwnBlockType.p);
    final focused = tester.widgetList<TextField>(find.byType(TextField)).where((t) => t.focusNode?.hasFocus ?? false);
    expect(focused, hasLength(1));
    await shoot(tester, 'write');
  });

  testWidgets('the «+» between two blocks adds right there', (tester) async {
    final note = _filled();
    await show(tester, note, editing: true);
    // The gap under the first block (the lead line).
    await tester.tap(find.bySemanticsLabel('اینجا بلاک اضافه کن').first);
    await tester.pumpAndSettle();
    expect(find.text('اینجا اضافه کن:'), findsOneWidget);
    await shoot(tester, 'gap');
    await tester.tap(find.descendant(of: find.ancestor(of: find.text('اینجا اضافه کن:'), matching: find.byType(Column)).first, matching: find.text('نکته')));
    await tester.pumpAndSettle();
    expect(note.blocks[1].type, OwnBlockType.tip);
    expect(note.blocks[2].type, OwnBlockType.def);
    expect(find.text('اینجا اضافه کن:'), findsNothing);
  });

  testWidgets('choosing words to hide', (tester) async {
    final note = _filled();
    await show(tester, note, editing: true);
    final warn = note.blocks.firstWhere((b) => b.type == OwnBlockType.warn);
    await tester.scrollUntilVisible(find.textContaining('ATP «خالص»'), 250, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('ATP «خالص»'));
    await tester.pumpAndSettle();
    // «کارتش کن» on the keyboard bar, then the «جای خالی» card type.
    await tester.tap(find.text('کارتش کن'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('جای خالی'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('کلمه‌ها رو انتخاب کن'));
    await tester.pumpAndSettle();
    expect(find.text('روی کلمه‌ها بزن'), findsOneWidget);
    await tester.tap(find.text('«خالص»'));
    await tester.pumpAndSettle();
    await shoot(tester, 'pick');
    await tester.tap(find.text('کارتش کن'));
    await tester.pumpAndSettle();
    expect(warn.cards, hasLength(1));
  });

  testWidgets('the flashcards tab lists questions only', (tester) async {
    await show(tester, _filled());
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('۳ کارت امروز'), findsOneWidget);
    await shoot(tester, 'cards');
  });

  testWidgets('the new note sheet', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    if (const String.fromEnvironment('SHOT_DIR').isNotEmpty) debugDisableShadows = false;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => RepaintBoundary(child: child),
      home: Builder(builder: (context) {
        return Scaffold(body: Center(child: TextButton(onPressed: () => showNewOwnNoteSheet(context, starter: starterBlocks), child: const Text('open'))));
      }),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'تنفس یاخته‌ای');
    await tester.pumpAndSettle();
    expect(find.text('بسازش'), findsOneWidget);
    await shoot(tester, 'create');
  });

  testWidgets('copy a bought block into my note', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    NotesStore.instance.attach(_NoRepo(), own: _Own());
    if (const String.fromEnvironment('SHOT_DIR').isNotEmpty) debugDisableShadows = false;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => RepaintBoundary(child: child),
      home: Builder(builder: (context) {
        return Scaffold(body: Center(child: TextButton(onPressed: () => showCopyToOwnSheet(context, noteId: 'n', cardKey: 'c'), child: const Text('open'))));
      }),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('جمع‌بندی شب امتحان'), findsOneWidget);
    expect(find.text('کارتش رو هم بیار'), findsOneWidget);
    await shoot(tester, 'copy');
  });
}
