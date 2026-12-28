import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_block_view.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/screens/notes/binder_sheets.dart';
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
  _Own([this.note]);

  /// The note whose cards get states.
  final OwnNote? note;

  @override
  Future<List<OwnNote>> list() async => [
        OwnNote(id: 'o1', title: 'زیست ۳، فصل ۵', cover: 'preset:stars', blockCount: 12),
        OwnNote(id: 'o2', title: 'جمع‌بندی شب امتحان', cover: 'preset:waves', blockCount: 4),
      ];

  @override
  Future<Map<String, OwnCardState>> cardStates(String id) async => {
        for (final (i, c) in (note?.blocks ?? const <OwnBlock>[]).expand((b) => b.cards).indexed) c.id: OwnCardState(level: i + 1, due: i < 3, hard: i == 0),
      };

  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Taps (or long-presses) the [label] control of [anchor]'s block (each
/// block has its card button beside its top, on the left).
Future<void> tapAbove(WidgetTester tester, Finder anchor, Pattern label, {bool long = false}) async {
  // A block not yet in the box has no mark: it goes in with a swipe to the
  // left (the same as the old empty mark's tap).
  if (label == 'کارت از این بخش') {
    final block = find.ancestor(
      of: anchor.first,
      matching: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('swipe-card-')),
    );
    await tester.drag(block.first, const Offset(-140, 0));
    await tester.pumpAndSettle();
    return;
  }
  final y = tester.getTopLeft(anchor.first).dy;
  // The card mark sits in the block's lower corner: the first one below
  // the anchor's top.
  final spots = find.bySemanticsLabel(label).evaluate().map((e) => tester.getCenter(find.byWidget(e.widget))).where((c) => c.dy > y).toList()
    ..sort((a, b) => a.dy.compareTo(b.dy));
  long ? await tester.longPressAt(spots.first) : await tester.tapAt(spots.first);
  await tester.pumpAndSettle();
}

/// The card toggle under a block, either way.
final cardToggle = RegExp('کارت از این بخش\$');

/// Reading a note: a long press on a block's card toggle opens its card sheet.
Future<void> openCardSheet(WidgetTester tester, String text) async {
  final anchor = find.textContaining(text, findRichText: true);
  final y = tester.getTopLeft(anchor.first).dy;
  final hasMark = find.bySemanticsLabel(cardToggle).evaluate().any((e) => tester.getCenter(find.byWidget(e.widget)).dy > y);
  // Not in the box yet: a swipe puts it in (or opens the sheet when words
  // must be picked); then the mark's long press opens the sheet.
  if (!hasMark) {
    await tapAbove(tester, anchor, 'کارت از این بخش');
    if (find.byType(BottomSheet).evaluate().isNotEmpty) return;
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  }
  await tapAbove(tester, anchor, cardToggle, long: true);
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
    expect(find.text('عنوان'), findsOneWidget);
    expect(find.text('متن'), findsOneWidget);
    await shoot(tester, 'new');
  });

  testWidgets('while typing, «این بلاک» on the keyboard bar deletes the block; the top undo brings it back', (tester) async {
    final note = _filled();
    await show(tester, note, editing: true);
    final before = note.blocks.length;
    // Tap straight into the text, like anyone would.
    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('کارهای این بلاک'), findsOneWidget, reason: 'the handle sits beside the block being typed in');
    await shoot(tester, 'typing');
    await tester.tap(find.bySemanticsLabel('این بلاک'));
    await tester.pumpAndSettle();
    expect(find.text('بلاک «متن»'), findsOneWidget);
    await tester.tap(find.text('پاکش کن'));
    await tester.pumpAndSettle();
    expect(note.blocks.length, before - 1);
    await shoot(tester, 'deleted');
    expect(find.text('برگردون'), findsNothing);
    await tester.tap(find.byTooltip('یه قدم برگرد'));
    await tester.pumpAndSettle();
    expect(note.blocks.length, before);
  });

  testWidgets('the keyboard bar: «+» opens the block list; bold and highlight over selected text', (tester) async {
    await show(tester, _filled(), editing: true);
    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();
    await shoot(tester, 'type-bar');
    final field = tester.widget<TextField>(find.byType(TextField).at(1));
    field.controller!.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.pump();
    tester.state<EditableTextState>(find.byType(EditableText).at(1)).showToolbar();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('menu-highlight')), findsOneWidget);
    await shoot(tester, 'selection-menu');
    field.controller!.selection = const TextSelection.collapsed(offset: 5);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('بلاک تازه زیر این'));
    await tester.pumpAndSettle();
    expect(find.text('چی اضافه کنم؟'), findsOneWidget);
    await shoot(tester, 'plus-list');
  });

  testWidgets('reading a note', (tester) async {
    await show(tester, _filled());
    expect(find.bySemanticsLabel('ویرایش'), findsOneWidget);
    expect(find.textContaining('کارت'), findsWidgets);
    await shoot(tester, 'read');
  });

  testWidgets('editing: the handle beside a block opens its menu; no bar covers the note', (tester) async {
    await show(tester, _filled(), editing: true);
    expect(find.bySemanticsLabel('کارهای این بلاک'), findsNothing, reason: 'only the block being worked on has a handle');
    // Tap the definition block's frame.
    await tester.tapAt(tester.getTopRight(find.text('تعریف').first) + const Offset(-20, -4));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('کارهای این بلاک'), findsOneWidget);
    expect(find.text('پاک'), findsNothing, reason: 'no bar at the bottom any more');
    await shoot(tester, 'selected');
    await tester.tap(find.bySemanticsLabel('کارهای این بلاک'));
    await tester.pumpAndSettle();
    expect(find.text('پاکش کن، با ۱ کارتش'), findsOneWidget);
    expect(find.text('کارت'), findsNothing, reason: 'cards are made while reading');
    await shoot(tester, 'menu');
  });

  testWidgets('the handle menu moves a block up and down, and makes a copy without cards', (tester) async {
    final note = _filled();
    await show(tester, note, editing: true);
    final def = note.blocks[1];
    Future<void> menu(String action) async {
      await tester.tap(find.bySemanticsLabel('کارهای این بلاک'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }

    await tester.tapAt(tester.getTopRight(find.text('تعریف').first) + const Offset(-20, -4));
    await tester.pumpAndSettle();
    await menu('ببر بالا');
    expect(note.blocks.first, same(def));
    await menu('ببر پایین');
    expect(note.blocks[1], same(def));
    await menu('یکی مثل این');
    expect(note.blocks[2].type, OwnBlockType.def);
    expect(note.blocks[2].term, def.term);
    expect(note.blocks[2].id, isNot(def.id));
    expect(note.blocks[2].cards, isEmpty);
    await shoot(tester, 'duplicated');
  });

  testWidgets('reading: a long press on the card toggle opens the card sheet', (tester) async {
    await show(tester, _filled());
    await tapAbove(tester, find.text('تعریف'), cardToggle, long: true);
    expect(find.bySemanticsLabel('واژه بعد معنی'), findsOneWidget);
    await shoot(tester, 'formats');
    await tester.tap(find.bySemanticsLabel(RegExp('^برگردوندن کارت')));
    await tester.pumpAndSettle();
    await shoot(tester, 'formats-flipped');
  });

  testWidgets('«بلاک تازه» after the last block opens every type', (tester) async {
    await show(tester, _filled(), editing: true);
    await tester.scrollUntilVisible(find.text('بنویس، یا «/» بزن'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await shoot(tester, 'end-row');
    await tester.tap(find.text('بلاک تازه'));
    await tester.pumpAndSettle();
    expect(find.text('چی اضافه کنم؟'), findsOneWidget);
    await shoot(tester, 'add');
  });

  testWidgets('«بنویس» adds a text block at the end, ready to type; «/» picks its type', (tester) async {
    final note = _filled();
    await show(tester, note, editing: true);
    final before = note.blocks.length;
    await tester.scrollUntilVisible(find.text('بنویس، یا «/» بزن'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('بنویس، یا «/» بزن'));
    await tester.pumpAndSettle();
    expect(note.blocks.length, before + 1);
    expect(note.blocks.last.type, OwnBlockType.p);
    final focused = tester.widgetList<TextField>(find.byType(TextField)).where((t) => t.focusNode?.hasFocus ?? false);
    expect(focused, hasLength(1));
    await tester.enterText(find.byType(TextField).last, '/');
    await tester.pumpAndSettle();
    expect(find.text('واژه یعنی…'), findsOneWidget);
    await shoot(tester, 'slash');
  });

  testWidgets('«بلاک تازه بعدش» in the handle menu adds right there', (tester) async {
    final note = _filled();
    await show(tester, note, editing: true);
    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('کارهای این بلاک'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بلاک تازه بعدش'));
    await tester.pumpAndSettle();
    expect(find.text('چی اضافه کنم؟'), findsOneWidget);
    await tester.tap(find.text('نکته').last);
    await tester.pumpAndSettle();
    expect(note.blocks[1].type, OwnBlockType.tip);
    expect(note.blocks[2].type, OwnBlockType.def);
    // The new block has the cursor (not the one the menu was opened from).
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    final focused = tester.widgetList<TextField>(find.byType(TextField)).where((t) => t.focusNode?.hasFocus ?? false);
    expect(focused.single.controller!.text, isEmpty);
    await shoot(tester, 'added-after');
  });

  testWidgets('sections live in the block menu (⋮)', (tester) async {
    await show(tester, _filled(), editing: true);
    await tester.tap(find.byType(OwnBlockView).first);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('کارهای این بلاک'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بخش‌های جزوه'));
    await tester.pumpAndSettle();
    expect(find.text('سه مرحله اصلی'), findsWidgets);
    expect(find.text('بخش تازه'), findsOneWidget);
    await shoot(tester, 'sections');
  });

  testWidgets('«مرتب کردن بلاک‌ها» from the block menu (⋮)', (tester) async {
    await show(tester, _filled(), editing: true);
    await tester.tap(find.byType(OwnBlockView).first);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('کارهای این بلاک'));
    await tester.pumpAndSettle();
    await shoot(tester, 'more');
    await tester.tap(find.text('مرتب کردن بلاک‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('سه مرحله اصلی'), findsOneWidget);
    await shoot(tester, 'reorder');
  });

  testWidgets('choosing words to hide', (tester) async {
    final note = _filled();
    await show(tester, note);
    final warn = note.blocks.firstWhere((b) => b.type == OwnBlockType.warn);
    await tester.scrollUntilVisible(find.textContaining('ATP «خالص»'), 250, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await tester.pumpAndSettle();
    await openCardSheet(tester, 'ATP «خالص»');
    await tester.tap(find.text('جای خالی'));
    await tester.pumpAndSettle();
    await shoot(tester, 'pick-empty');
    // The words are chips in the sheet; the preview follows each tap.
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('«خالص»')));
    await tester.pumpAndSettle();
    await shoot(tester, 'pick');
    await tester.tap(find.text('بذارش تو جعبه'));
    await tester.pumpAndSettle();
    expect(warn.cards.where((c) => c.answer.contains('خالص')), hasLength(1));
  });

  testWidgets('the flashcards tab lists questions only', (tester) async {
    await show(tester, _filled());
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('۳ کارت امروز'), findsOneWidget);
    await shoot(tester, 'cards');
    await tester.tap(find.text('تنفس یاخته‌ای یعنی چی؟'));
    await tester.pumpAndSettle();
    await shoot(tester, 'cards-flipped');
  });

  testWidgets('the new note sheet', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    if (const String.fromEnvironment('SHOT_DIR').isNotEmpty) debugDisableShadows = false;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => RepaintBoundary(child: child),
      home: Builder(builder: (context) {
        return Scaffold(body: Center(child: TextButton(onPressed: () => showWriteSheet(context, starter: starterBlocks, subject: 'زیست', chapter: ''), child: const Text('open'))));
      }),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'تنفس یاخته‌ای');
    await tester.pumpAndSettle();
    expect(find.text('شروع نوشتن'), findsOneWidget);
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

  testWidgets('reword a card, and where a picture comes from', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    if (const String.fromEnvironment('SHOT_DIR').isNotEmpty) debugDisableShadows = false;
    final card = _filled().blocks[1].cards.single;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => RepaintBoundary(child: child),
      home: Builder(builder: (context) {
        return Scaffold(
            body: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton(onPressed: () => showRewordSheet(context, card), child: const Text('reword')),
          TextButton(onPressed: () => showImageSourceSheet(context), child: const Text('picture')),
        ]));
      }),
    ));
    await tester.tap(find.text('reword'));
    await tester.pumpAndSettle();
    expect(find.text('سوال کارت'), findsOneWidget);
    await shoot(tester, 'reword');
    Navigator.of(tester.element(find.text('سوال کارت'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('picture'));
    await tester.pumpAndSettle();
    expect(find.text('دوربین'), findsOneWidget);
    await shoot(tester, 'picture');
  });

  testWidgets('flashcards tab: today and hard filters', (tester) async {
    final note = _filled();
    NotesStore.instance.attach(_NoRepo(), own: _Own(note));
    await show(tester, note);
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('امروز ۳'), findsOneWidget);
    await shoot(tester, 'cards-filters');
    await tester.tap(find.text('سخت‌ها ۱'));
    await tester.pumpAndSettle();
    expect(find.text('تنفس یاخته‌ای یعنی چی؟'), findsOneWidget);
  });

  testWidgets('once written and read, a definition has a card toggle under it', (tester) async {
    NotesStore.instance.attach(_NoRepo(), own: _Own());
    final note = _filled();
    note.blocks.insert(1, OwnBlock(type: OwnBlockType.def));
    await show(tester, note, editing: true);
    await tester.enterText(find.byType(TextField).at(2), 'گلیکولیز');
    await tester.enterText(find.byType(TextField).at(3), 'شکستن گلوکز');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('own-done')));
    await tester.pumpAndSettle();
    await shoot(tester, 'card-button');
    await tapAbove(tester, find.textContaining('گلیکولیز شکستن گلوکز', findRichText: true), 'کارت از این بخش');
    expect(note.blocks[1].cards, isNotEmpty);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the card toggle hint, once', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await show(tester, _filled());
    expect(find.text('هر بخش را به چپ بکشید تا به جعبهٔ لایتنر برود'), findsOneWidget);
    await shoot(tester, 'toggle-hint');
  });

  testWidgets('one tap: the bar under the block; two blanks: «همه در یک کارت»; selected text: «جای خالیش کن»', (tester) async {
    final note = _filled();
    note.blocks[1].cards = [];
    await show(tester, note);
    await tapAbove(tester, find.text('تعریف'), 'کارت از این بخش');
    expect(find.text('رفت تو جعبه'), findsOneWidget);
    await shoot(tester, 'made-bar');
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.textContaining('ATP «خالص»'), 250, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await tester.pumpAndSettle();
    final warn = find.textContaining('ATP «خالص»', findRichText: true);
    await tester.longPressAt(tester.getTopRight(warn.first) + const Offset(-60, 14));
    await tester.pumpAndSettle();
    await shoot(tester, 'select-menu');
    await tester.tap(find.text('جای خالیش کن'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('۴.')));
    await tester.pumpAndSettle();
    await shoot(tester, 'together-off');
    await tester.tap(find.text('همه در یک کارت'));
    await tester.pumpAndSettle();
    await shoot(tester, 'together-on');
  });
}

