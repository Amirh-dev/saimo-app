import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_auto_cards.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';

import '../tasks/support/app_fonts.dart';

/// From writing a note to its cards: several blocks made into cards at once,
/// two taps to write in a block, and one question at the end about cards
/// whose answer changed.

class _NoRepo implements NotesRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Own implements OwnNotesRepository {
  final resets = <String>[];
  int saves = 0;
  Map<String, OwnCardState> states = {};

  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async {
    saves++;
    resets.addAll(reset);
  }

  @override
  Future<Map<String, OwnCardState>> cardStates(String id) async => states;

  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OwnNote _note() {
  final def = OwnBlock(id: 'def', type: OwnBlockType.def, term: 'تنفس یاخته‌ای', text: 'شکستن گلوکز و ساختن ATP');
  def.cards = makeCards(def, formatsFor(def.type).first);
  final tip = OwnBlock(id: 'tip', type: OwnBlockType.def, term: 'گلیکولیز', text: 'شکستن گلوکز در سیتوپلاسم');
  tip.cards = makeCards(tip, formatsFor(tip.type).first);
  return OwnNote(id: 'f1', title: 'تنفس یاخته‌ای', blocks: [
    OwnBlock(id: 'p', type: OwnBlockType.p, text: 'متن ساده بدون هایلایت'),
    def,
    tip,
    OwnBlock(type: OwnBlockType.h2, text: 'سه مرحلهٔ اصلی'),
    OwnBlock(id: 'steps', type: OwnBlockType.steps, items: ['گلیکولیز', 'کربس', 'زنجیرهٔ الکترون']),
    OwnBlock(id: 'warn', type: OwnBlockType.warn, text: 'ATP «خالص» گلیکولیز ۲ تاست، نه ۴.'),
    OwnBlock(id: 'hl', type: OwnBlockType.p, text: 'کربس در ==بسترهٔ میتوکندری== انجام می‌شود.'),
  ]);
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({'own_card_swipe_hint_seen': true}));

  late _Own own;

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    });
    File('$dir/flow-$name.png').writeAsBytesSync(bytes!);
  }

  Future<void> show(WidgetTester tester, OwnNote note, {bool editing = false, Map<String, OwnCardState> states = const {}}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    own = _Own()..states = states;
    NotesStore.instance.attach(_NoRepo(), own: own);
    NotesStore.instance.set(ReviewBox.empty);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (_, child) => RepaintBoundary(child: child!),
      home: OwnNoteScreen(noteId: note.id, initial: note, startEditing: editing),
    ));
    await tester.pumpAndSettle();
  }

  test('which blocks can have a card with nothing to fill in', () {
    final auto = blocksWithoutCards(_note().blocks);
    expect(auto.map((a) => a.block.id), ['steps', 'warn', 'hl']);
    expect(auto.first.title, 'سه مرحلهٔ اصلی');
    expect(auto.last.kind, 'جای خالی');
    expect(auto.last.cards.single.answer, 'بسترهٔ میتوکندری');
    expect(auto.every((a) => a.cards.isNotEmpty), isTrue);
  });

  testWidgets('flashcards tab: several blocks become cards together', (tester) async {
    final note = _note();
    await show(tester, note);
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('۳ بخش هنوز کارت ندارد'), findsOneWidget);
    await shoot(tester, 'cards-tab');
    await tester.tap(find.byKey(const ValueKey('pick-blocks')));
    await tester.pumpAndSettle();
    expect(find.text('بخش‌ها را انتخاب کنید'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pick-steps')));
    await tester.tap(find.byKey(const ValueKey('pick-hl')));
    await tester.pumpAndSettle();
    await shoot(tester, 'pick');
    final steps = note.blocks[4], hl = note.blocks[6];
    final n = blocksWithoutCards(note.blocks).where((a) => a.block != note.blocks[5]).fold(0, (s, a) => s + a.cards.length);
    await tester.tap(find.textContaining(RegExp(r'^ساخت [۰-۹]+ کارت$')));
    await tester.pumpAndSettle();
    expect(steps.cards.length + hl.cards.length, n);
    expect(note.blocks[5].cards, isEmpty);
    expect(find.text('۱ بخش هنوز کارت ندارد'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(own.saves, greaterThan(0));
  });

  testWidgets('two quick taps on a block write in it; one tap or two slow ones don\'t', (tester) async {
    await show(tester, _note());
    final text = find.textContaining('متن ساده', findRichText: true);
    await tester.tap(text);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(text);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('در حال نوشتن'), findsNothing);
    await tester.tap(text);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(text);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('در حال نوشتن'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    await shoot(tester, 'double-tap');
  });

  testWidgets('changed answers are asked about once, after «تمام»', (tester) async {
    final note = _note();
    final a = note.blocks[1].cards.single.id, b = note.blocks[2].cards.single.id;
    await show(tester, note, editing: true, states: {a: const OwnCardState(level: 4), b: const OwnCardState(level: 3)});
    await tester.enterText(find.widgetWithText(TextField, 'شکستن گلوکز و ساختن ATP'), 'سوختن کامل چربی در ماهیچه');
    await tester.pumpAndSettle();
    // On to the next block: nothing is asked in the middle of writing.
    await tester.enterText(find.widgetWithText(TextField, 'شکستن گلوکز در سیتوپلاسم'), 'ساختن پروتئین در ریبوزوم');
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tap(find.byKey(const ValueKey('own-done')));
    await tester.pumpAndSettle();
    expect(find.text('جواب ۲ کارت تغییر کرده است'), findsOneWidget);
    await shoot(tester, 'start-over');
    // Only the second starts over.
    await tester.tap(find.text(note.blocks[1].cards.single.question).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تمام'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(own.resets, [b]);
  });

  testWidgets('cards never moved up the box are not asked about', (tester) async {
    final note = _note();
    await show(tester, note, editing: true, states: {note.blocks[1].cards.single.id: const OwnCardState()});
    await tester.enterText(find.widgetWithText(TextField, 'شکستن گلوکز و ساختن ATP'), 'سوختن کامل چربی در ماهیچه');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('own-done')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });
}
