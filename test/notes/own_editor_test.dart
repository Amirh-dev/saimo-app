import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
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

/// Taps (or long-presses) the [label] control right above [anchor] (each
/// block has its card button above it, on the left).
Future<void> tapAbove(WidgetTester tester, Finder anchor, Pattern label, {bool long = false}) async {
  final y = tester.getTopLeft(anchor.first).dy;
  final spots = find.bySemanticsLabel(label).evaluate().map((e) => tester.getCenter(find.byWidget(e.widget))).where((c) => c.dy < y).toList()
    ..sort((a, b) => b.dy.compareTo(a.dy));
  long ? await tester.longPressAt(spots.first) : await tester.tapAt(spots.first);
  await tester.pumpAndSettle();
}

/// The card toggle under a block, either way.
final cardToggle = RegExp('^کارت، ');

/// Reading a note: a long press on a block's card toggle opens its card sheet.
Future<void> openCardSheet(WidgetTester tester, String text) => tapAbove(tester, find.textContaining(text), cardToggle, long: true);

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
    // Same shape as every card: the input, the preview, «بساز».
    expect(find.text('روی کلمه‌هایی که باید پوشیده شن بزن'), findsOneWidget);
    expect(find.text('پیش‌نمایش کارت'), findsOneWidget);
    final make = find.widgetWithText(ReButton, 'بساز');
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

  testWidgets('deleting a block with cards waits for the undo card before saving', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.tap(find.text('شکستن گلوکز تو سیتوپلاسم'));
    await tester.pumpAndSettle();
    // Deleting isn't on the keyboard bar, next to «کارتش کن».
    expect(find.bySemanticsLabel('پاک'), findsNothing);
    await tester.tap(find.bySemanticsLabel('بستن کیبورد'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('پاک'));
    await tester.pump();
    expect(find.text('«تعریف» پاک شد، با ۱ کارتش'), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(own.saves, isEmpty, reason: 'the cards would lose their history');
    await tester.tap(find.text('برگردون'));
    await tester.pump(const Duration(seconds: 2));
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
    expect(find.text('ذخیره شد'), findsOneWidget);
    await tester.tap(find.text('تموم شد'));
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

  testWidgets('«+» shows only under the block being worked on', (tester) async {
    await show(tester, _note());
    expect(find.bySemanticsLabel('اینجا بلاک اضافه کن'), findsNothing);
    await tester.tap(find.text('متن اول'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('اینجا بلاک اضافه کن'), findsOneWidget);
    // The card count is its own row under the block.
    expect(find.bySemanticsLabel('۱ کارت'), findsOneWidget);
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
    await tester.tap(find.text('تموم شد'));
    await tester.pumpAndSettle();
    expect(find.text('فلش‌کارت‌ها'), findsOneWidget);
    await tester.tap(find.text('ویرایش'));
    await tester.pumpAndSettle();
    expect(find.text('فلش‌کارت‌ها'), findsNothing);
    // A block's card count opens the cards; the switch is there to come back.
    await tester.tap(find.bySemanticsLabel('۱ کارت'));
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
    await tester.tap(find.text('تموم شد'));
    await tester.pumpAndSettle();
    // Reading: on makes the card, off takes it out, «برگردون» brings it back.
    // A tip's card needs words picked: turning it on opens the card sheet.
    await tapAbove(tester, find.text('کربس دو دور می‌چرخه'), 'کارت، خاموش');
    expect(find.byType(BottomSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    // The definition's card is on: off takes it out, «برگردون» brings it back.
    final def = note.blocks[1];
    final made = def.cards.single.id;
    await tapAbove(tester, find.textContaining('گلیکولیز', findRichText: true), 'کارت، روشن');
    expect(def.cards, isEmpty);
    await tester.tap(find.text('برگردون'));
    await tester.pumpAndSettle();
    expect(def.cards.single.id, made, reason: 'the same card, with its history');
    // Off and on again: the usual card straight away, no sheet.
    await tapAbove(tester, find.textContaining('گلیکولیز', findRichText: true), 'کارت، روشن');
    await tester.pump(const Duration(seconds: 5));
    await tapAbove(tester, find.textContaining('گلیکولیز', findRichText: true), 'کارت، خاموش');
    expect(find.byType(BottomSheet), findsNothing);
    expect(def.cards, hasLength(1));
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the toggle is explained once, the first time', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await show(tester, _note(), editing: false);
    expect(find.text('این دکمه کارتش می‌کنه'), findsOneWidget);
    await tester.tap(find.text('فهمیدم'));
    await tester.pumpAndSettle();
    expect(find.text('این دکمه کارتش می‌کنه'), findsNothing);
    // Next time the note opens: no hint.
    await tester.pumpWidget(const SizedBox());
    await show(tester, _note(), editing: false);
    expect(find.text('این دکمه کارتش می‌کنه'), findsNothing);
  });

  testWidgets('writing: a block card count opens the flashcards', (tester) async {
    await show(tester, _note());
    await tester.tap(find.bySemanticsLabel('۱ کارت'));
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

  testWidgets('highlight and bold from the keyboard bar stick to the block', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.tap(find.text('متن اول'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField).at(1));
    field.controller!.selection = const TextSelection.collapsed(offset: 1);
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('هایلایت'));
    await tester.pumpAndSettle();
    expect(note.blocks.first.text, '==متن== اول');
    await tester.tap(find.bySemanticsLabel('بستن کیبورد'));
    await tester.pumpAndSettle();
    expect(note.blocks.first.text, '==متن== اول', reason: 'still there after leaving the field');
    await tester.pump(const Duration(seconds: 2));
    expect(own.saves.last, contains('==متن=='));
  });

  testWidgets('a card in the flashcards tab opens its block while reading, not writing', (tester) async {
    await show(tester, _note(), editing: false);
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('گلیکولیز یعنی چی؟'));
    await tester.pumpAndSettle();
    expect(find.text('ویرایش'), findsOneWidget);
    expect(find.text('تموم شد'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });
}
