import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/own/box_draw_screen.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_block_view.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';

import '../tasks/support/app_fonts.dart';

class _NoRepo implements NotesRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records every save; can be told to fail like a lost connection.
class _Own implements OwnNotesRepository {
  final List<String> saves = [];
  bool fail = false;

  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async {
    if (fail) throw Exception('offline');
    saves.add(note.blocksJson());
  }

  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}

  /// Null: an older server without card states.
  Map<String, OwnCardState>? states;

  @override
  Future<Map<String, OwnCardState>> cardStates(String id) async {
    final s = states;
    if (s == null) throw Exception('no such field');
    return s;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OwnNote _note() {
  final def = OwnBlock(type: OwnBlockType.def, term: 'گلیکولیز', text: 'شکستن گلوکز تو سیتوپلاسم');
  def.cards = makeCards(def, formatsFor(def.type).first);
  return OwnNote(id: 'e1', title: 'تنفس', blocks: [
    OwnBlock(type: OwnBlockType.p, text: 'متن اول'),
    def,
    OwnBlock(type: OwnBlockType.ul, items: ['میتوکندری', 'کلروپلاست']),
  ]);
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

  late _Own own;

  Future<void> show(WidgetTester tester, OwnNote note, {bool editing = true}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    own = _Own();
    NotesStore.instance.attach(_NoRepo(), own: own);
    NotesStore.instance.set(const ReviewBox(dueToday: 0, total: 1, levels: [1, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: []));
    await tester.pumpWidget(MaterialApp(home: OwnNoteScreen(noteId: note.id, initial: note, startEditing: editing)));
    await tester.pumpAndSettle();
  }

  testWidgets('blanks are chosen in the card sheet, with the card drawn as they are', (tester) async {
    final note = _note();
    await show(tester, note, editing: false);
    final list = note.blocks[2];
    await openCardSheet(tester, 'کلروپلاست');
    await tester.tap(find.text('جای خالی'));
    await tester.pumpAndSettle();
    // Same shape as «کارت تازه»: the words, the preview, «بذارش تو جعبه».
    expect(find.text('روی کلمه‌ای که باید جای خالی بشه بزن'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^برگردوندن کارت')), findsOneWidget);
    expect(find.text('یه کلمه انتخاب کن'), findsOneWidget);
    final make = find.widgetWithText(ReButton, 'بذارش تو جعبه');
    expect(tester.widget<ReButton>(make).onPressed, isNull, reason: 'nothing chosen yet');
    final sheet = find.byType(BottomSheet);
    await tester.tap(find.descendant(of: sheet, matching: find.text('کلروپلاست')).first);
    await tester.pumpAndSettle();
    expect(tester.widget<ReButton>(make).onPressed, isNotNull);
    await tester.tap(make);
    await tester.pumpAndSettle();
    expect(list.cards.where((c) => c.answer == 'کلروپلاست'), hasLength(1));
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('deleting a block with cards holds the save a little; the top undo brings it back', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.tap(find.text('شکستن گلوکز تو سیتوپلاسم'));
    await tester.pumpAndSettle();
    // Deleting is in the block's menu, from the keyboard bar's «این بلاک».
    await tester.tap(find.bySemanticsLabel('این بلاک'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاکش کن، با ۱ کارتش'));
    await tester.pumpAndSettle();
    expect(note.blocks, hasLength(2));
    expect(find.text('برگردون'), findsNothing, reason: 'no undo card: the top bar has undo');
    await tester.pump(const Duration(seconds: 2));
    expect(own.saves, isEmpty, reason: "an undo right away must keep the cards' history");
    await tester.tap(find.byTooltip('یه قدم برگرد'));
    await tester.pump(const Duration(seconds: 6)); // the hold ends, then it saves
    expect(note.blocks, hasLength(3));
    expect(own.saves.last, contains(note.blocks[1].cards.single.id));
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a failed save is tried again by itself', (tester) async {
    final note = _note();
    await show(tester, note);
    own.fail = true;
    await tester.enterText(find.text('متن اول'), 'متن دوم');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('فقط رو گوشیت'), findsOneWidget);
    expect(OwnNotesRepository.hasDraft('e1'), isTrue);
    own.fail = false;
    await tester.pump(const Duration(seconds: 4));
    expect(own.saves.last, contains('متن دوم'));
    expect(find.text('در حال نوشتن'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('own-done')));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('undo brings typed text back, redo takes it again', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.enterText(find.text('متن اول'), 'یه چیز دیگه');
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('یه قدم برگرد'));
    await tester.pumpAndSettle();
    expect(note.blocks.first.text, 'متن اول');
    expect(find.text('متن اول'), findsOneWidget);
    await tester.tap(find.byTooltip('دوباره'));
    await tester.pumpAndSettle();
    expect(note.blocks.first.text, 'یه چیز دیگه');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('no button changes the block type', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.tap(find.text('متن اول'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('نوع بلاک'), findsNothing);
    expect(find.text('نوع'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('flashcards tab: reword a card, or take it out of the box', (tester) async {
    final note = _note();
    await show(tester, note, editing: false);
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('بیشتر').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('سوالش رو خودم بنویسم'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'گلیکولیز کجاست؟');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذخیره'));
    await tester.pumpAndSettle();
    expect(note.blocks[1].cards.single.front, 'گلیکولیز کجاست؟');
    expect(find.text('سوال خودم'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('بیشتر').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('از جعبه درش بیار'));
    await tester.pumpAndSettle();
    expect(note.blocks[1].cards, isEmpty);
    await tester.tap(find.text('برگردون'));
    await tester.pumpAndSettle();
    expect(note.blocks[1].cards, hasLength(1));
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the block handle shows only beside the block being worked on', (tester) async {
    await show(tester, _note());
    expect(find.bySemanticsLabel('کارهای این بلاک'), findsNothing);
    await tester.tap(find.text('متن اول'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('کارهای این بلاک'), findsOneWidget);
    expect(find.bySemanticsLabel('پاک کردن این بلاک'), findsNothing, reason: 'deleting is in the handle menu');
    // Writing shows no card labels: the count is in the handle's menu.
    expect(find.bySemanticsLabel('۱ کارت'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('«پاکش کن» in the handle menu deletes at once; undo brings it back', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.tap(find.text('متن اول'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('کارهای این بلاک'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاکش کن'));
    await tester.pumpAndSettle();
    expect(note.blocks.map((b) => b.type), [OwnBlockType.def, OwnBlockType.ul]);
    await tester.tap(find.byTooltip('یه قدم برگرد'));
    await tester.pumpAndSettle();
    expect(note.blocks.first.text, 'متن اول');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('holding the handle still opens the same menu; holding and moving drags the block', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.tap(find.text('متن اول'));
    await tester.pumpAndSettle();
    final grip = find.bySemanticsLabel('کارهای این بلاک');
    await tester.longPress(grip);
    await tester.pumpAndSettle();
    expect(find.text('پاکش کن'), findsOneWidget);
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();
    expect(find.text('پاکش کن'), findsNothing);
    // Hold, then move down: the block moves, no menu.
    final g = await tester.startGesture(tester.getCenter(grip));
    await tester.pump(const Duration(milliseconds: 700));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, 25));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('پاکش کن'), findsNothing);
    expect(note.blocks.first.text, isNot('متن اول'));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('back while writing ends writing and stays on the note; back again leaves', (tester) async {
    await show(tester, _note());
    expect(find.byKey(const ValueKey('own-done')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('own-done')), findsNothing);
    expect(find.bySemanticsLabel('ویرایش'), findsOneWidget, reason: 'reading the same note');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('backspace in an empty block deletes it and goes to the end of the one before', (tester) async {
    final note = _note();
    note.blocks.add(OwnBlock(type: OwnBlockType.p, text: 'آخری'));
    note.blocks.add(OwnBlock(type: OwnBlockType.p));
    await show(tester, note);
    await tester.tap(find.byType(TextField).last);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    expect(note.blocks, hasLength(4));
    final focused = tester.widgetList<TextField>(find.byType(TextField)).where((t) => t.focusNode?.hasFocus ?? false).single;
    expect(focused.controller!.text, 'آخری');
    expect(focused.controller!.selection.baseOffset, 'آخری'.length);
    // A block with text keeps its backspace for the text.
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    expect(note.blocks, hasLength(4));
    await tester.pump(const Duration(seconds: 2));
  });

  group('a new block while typing', () {
    TextField focused(WidgetTester tester) => tester.widgetList<TextField>(find.byType(TextField)).singleWhere((t) => t.focusNode?.hasFocus ?? false);

    testWidgets('«+» on the keyboard bar opens the block list; a pick goes under this block, ready to type', (tester) async {
      final note = _note();
      await show(tester, note);
      await tester.tap(find.text('متن اول'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('بلاک تازه زیر این'));
      await tester.pumpAndSettle();
      expect(find.text('چی اضافه کنم؟'), findsOneWidget);
      await tester.tap(find.text('تیتر').last);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(note.blocks[1].type, OwnBlockType.h2);
      expect(focused(tester).controller!.text, isEmpty, reason: 'the new block has the keyboard');
      expect(find.bySemanticsLabel('بلاک تازه زیر این'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('the keyboard bar sits right on the keyboard, and the page ends above it', (tester) async {
      await show(tester, _note());
      await tester.tap(find.text('متن اول'));
      await tester.pumpAndSettle();
      final dpr = tester.view.devicePixelRatio;
      tester.view.viewInsets = FakeViewPadding(bottom: 300 * dpr);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final screen = tester.view.physicalSize.height / dpr;
      final keyboardTop = screen - 300;
      final tool = tester.getRect(find.bySemanticsLabel('بستن کیبورد'));
      expect(tool.bottom, closeTo(keyboardTop - 7, 1), reason: 'not lifted a second keyboard height');
      final list = tester.getRect(find.byType(ReorderableListView));
      expect(list.bottom, closeTo(keyboardTop - 59, 1), reason: 'blocks never slide under the bar');
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('Enter twice at the end of a text starts a text block', (tester) async {
      final note = _note();
      await show(tester, note);
      await tester.tap(find.text('متن اول'));
      await tester.pumpAndSettle();
      // One Enter at a time, as a keyboard sends them.
      await tester.enterText(find.byType(TextField).at(1), 'متن اول\n');
      await tester.pump();
      expect(note.blocks, hasLength(3), reason: 'one Enter is just a new line');
      await tester.enterText(find.byType(TextField).at(1), 'متن اول\n\n');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(note.blocks.first.text, 'متن اول');
      expect(note.blocks[1].type, OwnBlockType.p);
      expect(note.blocks[1].text, isEmpty);
      expect(note.blocks, hasLength(4));
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('Enter in a heading starts a text block', (tester) async {
      final note = OwnNote(id: 'h1', title: 'تیتر', blocks: [OwnBlock(type: OwnBlockType.h2, text: 'بخش اول')]);
      await show(tester, note);
      await tester.enterText(find.byType(TextField).at(1), 'بخش اول\n');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(note.blocks.map((b) => b.type), [OwnBlockType.h2, OwnBlockType.p]);
      expect(note.blocks.first.text, 'بخش اول');
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('Enter in an empty last list item leaves the list', (tester) async {
      final list = OwnBlock(type: OwnBlockType.ul, items: ['یک', '']);
      final note = OwnNote(id: 'l1', title: 'لیست', blocks: [list]);
      await show(tester, note);
      await tester.tap(find.byType(TextField).last);
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(list.items, ['یک']);
      expect(note.blocks.map((b) => b.type), [OwnBlockType.ul, OwnBlockType.p]);
      await tester.pump(const Duration(seconds: 2));
    });
  });

  group('backspace at the start of a field', () {
    Finder field(String text) => find.byWidgetPredicate((w) => w is TextField && w.controller?.text == text);
    TextField focused(WidgetTester tester) => tester.widgetList<TextField>(find.byType(TextField)).singleWhere((t) => t.focusNode?.hasFocus ?? false);
    Future<void> backspaceIn(WidgetTester tester, Finder f, {int at = 0}) async {
      await tester.tap(f.last);
      await tester.pumpAndSettle();
      final c = tester.widget<TextField>(f.last).controller!;
      c.selection = TextSelection.collapsed(offset: at);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
    }

    testWidgets('a list loses its empty items first, then itself', (tester) async {
      final list = OwnBlock(type: OwnBlockType.ul, items: ['یک', '', '']);
      final note = OwnNote(id: 'b1', title: 'لیست', blocks: [OwnBlock(type: OwnBlockType.p, text: 'بالا'), list]);
      await show(tester, note);
      await backspaceIn(tester, field(''));
      expect(list.items, ['یک', '']);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(list.items, ['یک']);
      expect(focused(tester).controller!.text, 'یک');
      expect(note.blocks, hasLength(2), reason: 'the list still has text');
      // Its last item emptied: then the list itself goes.
      list.items = [''];
      await tester.pumpWidget(const SizedBox());
      await show(tester, note);
      await backspaceIn(tester, field('').last);
      expect(note.blocks, hasLength(1));
      expect(focused(tester).controller!.text, 'بالا');
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('an item with text joins the one above', (tester) async {
      final list = OwnBlock(type: OwnBlockType.steps, items: ['گلیکولیز', ' و کربس']);
      final note = OwnNote(id: 'b2', title: 'لیست', blocks: [list]);
      await show(tester, note);
      await backspaceIn(tester, field(' و کربس'));
      expect(list.items, ['گلیکولیز و کربس']);
      final c = focused(tester).controller!;
      expect(c.selection.baseOffset, 'گلیکولیز'.length, reason: 'the cursor stays where the two met');
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('a definition goes from its meaning back to its word, and only when empty, away', (tester) async {
      final def = OwnBlock(type: OwnBlockType.def, term: 'واژه');
      final note = OwnNote(id: 'b3', title: 'تعریف', blocks: [OwnBlock(type: OwnBlockType.p, text: 'بالا'), def]);
      await show(tester, note);
      // The meaning field is the empty one.
      await backspaceIn(tester, field(''));
      expect(focused(tester).controller!.text, 'واژه');
      expect(note.blocks, hasLength(2));
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('a test keeps two options; an empty option goes', (tester) async {
      final test = OwnBlock(type: OwnBlockType.test, text: 'کدوم؟', items: ['الف', 'ب', ''], answer: 1);
      final note = OwnNote(id: 'b4', title: 'تست', blocks: [test]);
      await show(tester, note);
      // The empty fields: source, the third option, the worked answer.
      await backspaceIn(tester, field('').at(1));
      expect(test.items, ['الف', 'ب']);
      expect(test.answer, 1);
      expect(focused(tester).controller!.text, 'ب');
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('an empty table row goes from its first cell', (tester) async {
      final table = OwnBlock(type: OwnBlockType.table, rows: [
        ['این', 'اون'],
        ['۱', '۲'],
        ['', ''],
      ]);
      final note = OwnNote(id: 'b5', title: 'جدول', blocks: [table]);
      await show(tester, note);
      // The first cell of the empty row (cells run right to left).
      await backspaceIn(tester, field('').first);
      expect(table.rows, hasLength(2));
      expect(focused(tester).controller!.text, '۲');
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('a picture is never taken by backspace', (tester) async {
      final fig = OwnBlock(type: OwnBlockType.figure, image: 'k1', imageUrl: 'https://x.test/a.jpg');
      final note = OwnNote(id: 'b6', title: 'عکس', blocks: [OwnBlock(type: OwnBlockType.p, text: 'بالا'), fig]);
      await show(tester, note);
      await backspaceIn(tester, field(''));
      expect(note.blocks, hasLength(2));
      await tester.pump(const Duration(seconds: 2));
    });
  });

  testWidgets('«مرتب کردن بلاک‌ها» shows one line per block to drag', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.tap(find.byType(OwnBlockView).first);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('کارهای این بلاک'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مرتب کردن بلاک‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('مرتب کردن بلاک‌ها'), findsOneWidget);
    expect(find.text('میتوکندری'), findsOneWidget, reason: 'a list shows its first line');
    final handle = find.bySemanticsLabel('جابه‌جا کردن').first;
    final drag = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 5; i++) {
      await drag.moveBy(const Offset(0, 14));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(note.blocks.first.type, OwnBlockType.def);
    expect(note.blocks[1].text, 'متن اول');
    await tester.tap(find.text('تمام').first);
    await tester.pumpAndSettle();
    expect(find.byType(OwnBlockView), findsNWidgets(3));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('«/» in an empty block picks its type', (tester) async {
    final note = _note();
    note.blocks.add(OwnBlock(type: OwnBlockType.p));
    await show(tester, note);
    await tester.enterText(find.byType(TextField).last, '/تع');
    await tester.pumpAndSettle();
    expect(find.text('واژه یعنی…'), findsOneWidget);
    expect(find.text('اسم یه بخش'), findsNothing);
    await tester.tap(find.bySemanticsLabel('تعریف').last);
    await tester.pumpAndSettle();
    expect(note.blocks.last.type, OwnBlockType.def);
    expect(note.blocks.last.text, isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('«# » makes a heading', (tester) async {
    final note = _note();
    note.blocks.add(OwnBlock(type: OwnBlockType.p));
    await show(tester, note);
    await tester.enterText(find.byType(TextField).last, '# ');
    await tester.pumpAndSettle();
    expect(note.blocks.last.type, OwnBlockType.h2);
    expect(note.blocks.last.text, isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the note and flashcards switch shows only while reading', (tester) async {
    await show(tester, _note());
    expect(find.text('فلش‌کارت‌ها'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('own-done')));
    await tester.pumpAndSettle();
    expect(find.text('فلش‌کارت‌ها'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('ویرایش'));
    await tester.pumpAndSettle();
    expect(find.text('فلش‌کارت‌ها'), findsNothing);
    // A block's «کارت‌هاش» opens the cards; the switch is there to come back.
    await tester.tap(find.text('شکستن گلوکز تو سیتوپلاسم'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('این بلاک'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('کارت‌هاش'));
    await tester.pumpAndSettle();
    expect(find.text('فلش‌کارت‌ها'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a new note is just one text block, no layouts', (tester) async {
    final note = OwnNote(id: 'e2', title: 'لغت', blocks: [OwnBlock(type: OwnBlockType.p)]);
    await show(tester, note);
    expect(find.text('از کجا شروع کنیم؟'), findsNothing);
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('cards are made while reading, with a toggle under each block', (tester) async {
    final note = _note();
    final tip = OwnBlock(type: OwnBlockType.tip, text: 'کربس دو دور می‌چرخه');
    note.blocks.add(tip);
    // Writing has no card tools at all.
    await show(tester, note);
    expect(find.bySemanticsLabel(cardToggle), findsNothing);
    await tester.tap(find.text('متن اول'));
    await tester.pumpAndSettle();
    expect(find.text('کارتش کن'), findsNothing, reason: 'not on the keyboard bar');
    await tester.tap(find.bySemanticsLabel('بستن کیبورد'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('کارت'), findsNothing, reason: 'nor on the block bar');
    await tester.tap(find.byKey(const ValueKey('own-done')));
    await tester.pumpAndSettle();
    // Reading: each block's card mark sits in its lower corner. A tip's
    // card needs words picked: its mark opens the card sheet.
    await tapAbove(tester, find.text('کربس دو دور می‌چرخه'), 'کارت از این بخش');
    expect(find.byType(BottomSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    // The definition has a card: its mark lists it, a tap takes nothing out.
    final def = note.blocks[1];
    await tapAbove(tester, find.textContaining('گلیکولیز', findRichText: true), RegExp(r'^\S+ کارت از این بخش'));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(def.cards, hasLength(1));
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    // Without cards: the usual card straight away, no sheet, and a bar
    // under the block offers another kind.
    final state = tester.state(find.byType(OwnNoteScreen)) as dynamic;
    def.cards = [];
    state.setState(() {});
    await tester.pumpAndSettle();
    await tapAbove(tester, find.textContaining('گلیکولیز', findRichText: true), 'کارت از این بخش');
    expect(find.byType(BottomSheet), findsNothing);
    expect(def.cards, hasLength(1));
    expect(find.text('رفت تو جعبه'), findsOneWidget);
    await tester.tap(find.text('نوعش رو عوض کن'));
    await tester.pumpAndSettle();
    expect(find.text('از این تعریف کارت بساز'), findsOneWidget);
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    expect(find.text('رفت تو جعبه'), findsNothing, reason: 'the bar goes once the sheet opens');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('reading: a block swiped to the left goes into the box', (tester) async {
    final note = _note();
    final def = note.blocks[1];
    def.cards = [];
    await show(tester, note, editing: false);
    final block = find.byKey(ValueKey('swipe-card-${def.id}'));
    expect(block, findsOneWidget);
    // A short pull does nothing.
    await tester.drag(block, const Offset(-40, 0));
    await tester.pumpAndSettle();
    expect(def.cards, isEmpty);
    await tester.drag(block, const Offset(-140, 0));
    await tester.pumpAndSettle();
    expect(def.cards, hasLength(1));
    expect(find.text('رفت تو جعبه'), findsOneWidget);
    // Already in the box: nothing more is made.
    await tester.drag(block, const Offset(-140, 0));
    await tester.pumpAndSettle();
    expect(def.cards, hasLength(1));
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the toggle is explained once, the first time', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await show(tester, _note(), editing: false);
    expect(find.text('هر بخش را به چپ بکشید تا به جعبهٔ لایتنر برود'), findsOneWidget);
    await tester.tap(find.text('فهمیدم'));
    await tester.pumpAndSettle();
    expect(find.text('هر بخش را به چپ بکشید تا به جعبهٔ لایتنر برود'), findsNothing);
    // Next time the note opens: no hint.
    await tester.pumpWidget(const SizedBox());
    await show(tester, _note(), editing: false);
    expect(find.text('هر بخش را به چپ بکشید تا به جعبهٔ لایتنر برود'), findsNothing);
  });

  testWidgets('writing: «کارت‌هاش» in the handle menu opens the flashcards', (tester) async {
    await show(tester, _note());
    await tester.tap(find.text('شکستن گلوکز تو سیتوپلاسم'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('کارهای این بلاک'));
    await tester.pumpAndSettle();
    expect(find.textContaining('۱ کارت تو جعبه داره'), findsOneWidget);
    await tester.tap(find.text('کارت‌هاش'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('بیشتر'), findsWidgets, reason: 'the flashcards tab is open');
  });

  testWidgets('flashcards tab filters by today and hard cards', (tester) async {
    final note = _note();
    final more = OwnBlock(type: OwnBlockType.def, term: 'کربس', text: 'چرخه تو میتوکندری');
    more.cards = makeCards(more, formatsFor(more.type).first);
    note.blocks.add(more);
    await show(tester, note, editing: false);
    own.states = {
      note.blocks[1].cards.single.id: const OwnCardState(level: 1, due: true, hard: true),
      more.cards.single.id: const OwnCardState(level: 3),
    };
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('همه ۲'), findsOneWidget);
    expect(find.text('امروز ۱'), findsOneWidget);
    await tester.tap(find.text('سخت‌ها ۱'));
    await tester.pumpAndSettle();
    expect(find.textContaining('گلیکولیز'), findsWidgets);
    expect(find.textContaining('کربس'), findsNothing);
  });

  testWidgets('flashcards tab has no filters on an older server', (tester) async {
    await show(tester, _note(), editing: false);
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    expect(find.textContaining('همه'), findsNothing);
  });

  testWidgets('highlight and bold sit over selected text, and stick to the block', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.tap(find.text('متن اول'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('هایلایت'), findsNothing, reason: 'not on the keyboard bar any more');
    final field = tester.widget<TextField>(find.byType(TextField).at(1));
    field.controller!.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
    await tester.pump();
    tester.state<EditableTextState>(find.byType(EditableText).at(1)).showToolbar();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('menu-bold')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('menu-highlight')));
    await tester.pumpAndSettle();
    expect(note.blocks.first.text, '==متن== اول');
    await tester.tap(find.bySemanticsLabel('بستن کیبورد'));
    await tester.pumpAndSettle();
    expect(note.blocks.first.text, '==متن== اول', reason: 'still there after leaving the field');
    await tester.pump(const Duration(seconds: 2));
    expect(own.saves.last, contains('==متن=='));
  });

  testWidgets('a card in the flashcards tab flips to its answer; «برو سر بلاکش» is in «⋯»', (tester) async {
    await show(tester, _note(), editing: false);
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('شکستن گلوکز تو سیتوپلاسم'), findsNothing, reason: 'the answer is on the back');
    await tester.tap(find.text('گلیکولیز یعنی چی؟'));
    await tester.pumpAndSettle();
    expect(find.text('شکستن گلوکز تو سیتوپلاسم'), findsOneWidget);
    expect(find.text('جواب'), findsOneWidget);
    expect(find.bySemanticsLabel('بیشتر'), findsWidgets, reason: 'still on the flashcards tab');
    await tester.tap(find.text('شکستن گلوکز تو سیتوپلاسم'));
    await tester.pumpAndSettle();
    expect(find.text('گلیکولیز یعنی چی؟'), findsOneWidget);
    // The block is one step away, in «⋯»; the note stays in reading.
    await tester.tap(find.bySemanticsLabel('بیشتر').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('برو سر بلاکش'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('ویرایش'), findsOneWidget);
    expect(find.byKey(const ValueKey('own-done')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the card sheet: «همه در یک کارت» makes one card with every blank', (tester) async {
    final note = _note();
    final tip = OwnBlock(type: OwnBlockType.tip, text: 'کربس دو دور می‌چرخه چون دو استیل ساخته میشه');
    note.blocks.add(tip);
    await show(tester, note, editing: false);
    await tester.scrollUntilVisible(find.text('کربس دو دور می‌چرخه چون دو استیل ساخته میشه', findRichText: true), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tapAbove(tester, find.text('کربس دو دور می‌چرخه چون دو استیل ساخته میشه', findRichText: true), 'کارت از این بخش');
    final sheet = find.byType(BottomSheet);
    expect(find.text('همه در یک کارت'), findsNothing, reason: 'only from two blanks on');
    await tester.tap(find.descendant(of: sheet, matching: find.text('کربس')));
    await tester.tap(find.descendant(of: sheet, matching: find.text('استیل')));
    await tester.pumpAndSettle();
    expect(find.text('۲ کارت بذار تو جعبه'), findsOneWidget);
    expect(find.text('کارت ۱ از ۲'), findsOneWidget);
    await tester.tap(find.text('همه در یک کارت'));
    await tester.pumpAndSettle();
    expect(find.text('کارت ۱ از ۲'), findsNothing);
    await tester.tap(find.text('بذارش تو جعبه'));
    await tester.pumpAndSettle();
    expect(tip.cards, hasLength(1));
    expect(tip.cards.single.cloze.where((p) => p.blank).map((p) => p.text), ['کربس', 'استیل']);
    // A block with several cards: a tap on its green button opens the sheet
    // (every card listed), never takes them all out at once.
    tip.cards = makeCards(tip, formatsFor(tip.type).first, picks: ['کربس', 'استیل']);
    await tester.pumpWidget(const SizedBox());
    await show(tester, note, editing: false);
    await tester.scrollUntilVisible(find.text('کربس دو دور می‌چرخه چون دو استیل ساخته میشه', findRichText: true), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tapAbove(tester, find.text('کربس دو دور می‌چرخه چون دو استیل ساخته میشه', findRichText: true), RegExp('^۲ کارت از این بخش'));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('تو جعبه: ۲ کارت'), findsOneWidget);
    expect(tip.cards, hasLength(2));
  });

  testWidgets('reading: selected words → «جای خالیش کن» opens the sheet with them chosen', (tester) async {
    final note = _note();
    final tip = OwnBlock(type: OwnBlockType.tip, text: 'کربس دو دور می‌چرخه');
    note.blocks.add(tip);
    await show(tester, note, editing: false);
    await tester.scrollUntilVisible(find.text('کربس دو دور می‌چرخه', findRichText: true), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final text = find.text('کربس دو دور می‌چرخه', findRichText: true);
    // A long press selects the word under the finger (the right end is «کربس»).
    await tester.longPressAt(tester.getTopRight(text) + const Offset(-14, 12));
    await tester.pumpAndSettle();
    expect(find.text('جای خالیش کن'), findsOneWidget);
    await tester.tap(find.text('جای خالیش کن'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    final make = find.widgetWithText(ReButton, 'بذارش تو جعبه');
    expect(tester.widget<ReButton>(make).onPressed, isNotNull, reason: 'the selected word is already chosen');
    await tester.tap(make);
    await tester.pumpAndSettle();
    expect(tip.cards.single.answer, 'کربس');
  });

  testWidgets('a picture in a note reopened later (no upload address) still goes into the box', (tester) async {
    final note = _note();
    // As it comes back from the server: only the picture's key.
    final pic = OwnBlock(type: OwnBlockType.figure, image: 'own/pic-1.jpg');
    note.blocks.insert(0, pic);
    await show(tester, note, editing: false);
    await tester.drag(find.byKey(ValueKey('swipe-card-${pic.id}')), const Offset(-140, 0));
    await tester.pumpAndSettle();
    expect(find.text('از این عکس کارت بساز'), findsOneWidget);
    await tester.tap(find.text('برچسب بچسبون').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BoxDrawScreen), findsOneWidget, reason: 'the picture opens to put برچسب on it');
    expect(tester.widget<BoxDrawScreen>(find.byType(BoxDrawScreen)).imageUrl, pic.pictureUrl);
  });
}

