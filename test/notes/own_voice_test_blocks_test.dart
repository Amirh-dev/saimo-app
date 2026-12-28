import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/inline_media.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_inline.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/voice_recorder.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_voice_sheet.dart';

import '../tasks/support/app_fonts.dart';

class _Mic implements VoiceCapture {
  final _levels = StreamController<double>.broadcast();

  @override
  String get fileName => 'voice.m4a';
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<void> start() async {}
  @override
  Stream<double> get levels => _levels.stream;
  void level(double v) => _levels.add(v);
  @override
  Future<(Uint8List, String?)?> stop() async => (Uint8List.fromList([1, 2, 3]), null);
  @override
  Future<void> cancel() async {}
}

class _Repo implements NotesRepository {
  _Repo(this.media);
  final Map<String, FreeCardLimit> media;

  @override
  Future<Map<String, FreeCardLimit>> freeCardLimits() async => const {};
  @override
  Future<Map<String, FreeCardLimit>> ownMediaLimits() async => media;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Own implements OwnNotesRepository {
  bool refuse = false;
  int saves = 0;

  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async {
    if (refuse && note.blocks.any((b) => b.audio == 'u1/late.m4a')) throw const GraphQLRawException('free media limit reached: voice 10');
    saves++;
  }

  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}
  @override
  Future<Map<String, OwnCardState>> cardStates(String id) async => throw Exception('no such field');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OwnBlock _test() => OwnBlock(
      type: OwnBlockType.test,
      text: 'گلوله‌ای از ارتفاع ۴۵ متری رها می‌شه. چند ثانیه طول می‌کشه تا به زمین برسه؟ (g = 10 m/s²)',
      items: ['۲', '۳', '۴٫۵', '۹'],
      answer: 1,
      sub: 'h = ½gt² پس ۴۵ = ۵t² و t = ۳ ثانیه.',
      label: 'کنکور ۱۴۰۲ تجربی',
    );

OwnBlock _voice() => OwnBlock(
      type: OwnBlockType.voice,
      audio: 'u1/ab.m4a',
      secs: 84,
      wave: const [20, 60, 35, 80, 45, 70, 30, 55, 90, 40, 65, 25, 50, 75, 35, 60],
      text: 'توضیح خودم از کل چرخه، قبل امتحان گوش بدم',
    );

void main() {
  setUpAll(loadAppFonts);

  group('cards', () {
    test('a voice block asks to explain out loud, the voice on the back', () {
      final v = _voice();
      final blocks = [OwnBlock(type: OwnBlockType.h2, text: 'چرخه کربس'), v];
      final cards = makeCards(v, formatsFor(v.type).single, heading: headingBefore(blocks, v));
      expect(cards, hasLength(1));
      expect(cards.single.front, '«چرخه کربس» رو بلند توضیح بده.');
      expect(cards.single.audio, 'u1/ab.m4a');
      expect(cards.single.back, contains('توضیح خودم'));
      expect(makeCards(OwnBlock(type: OwnBlockType.voice), formatsFor(OwnBlockType.voice).single), isEmpty);
    });

    test('a test block makes a choice card; empty options drop out', () {
      final t = _test()..items = ['۲', '', '۳', '۹'];
      t.answer = 2;
      final c = makeCards(t, formatsFor(t.type).single).single;
      expect(c.kind, ReviewKind.choice);
      expect(c.options, ['۲', '۳', '۹']);
      expect(c.correct, 1);
      expect(c.answer, '۳');
      expect(c.note, contains('t = ۳'));
      t.answer = null;
      expect(makeCards(t, formatsFor(t.type).single), isEmpty, reason: 'no right answer yet');
    });

    test('blocks and cards keep everything through JSON', () {
      final t = _test()..cards = makeCards(_test(), formatsFor(OwnBlockType.test).single);
      final v = _voice()..cards = makeCards(_voice(), formatsFor(OwnBlockType.voice).single);
      final back = [for (final b in [t, v]) OwnBlock.fromJson(b.toJson())];
      expect(back[0].answer, 1);
      expect(back[0].label, 'کنکور ۱۴۰۲ تجربی');
      expect(back[0].cards.single.options, hasLength(4));
      expect(back[0].cards.single.correct, 1);
      expect(back[1].audio, 'u1/ab.m4a');
      expect(back[1].secs, 84);
      expect(back[1].wave, hasLength(16));
      expect(back[1].cards.single.audio, 'u1/ab.m4a');
    });

    test('rebuilding keeps a test card in step with its block', () {
      final t = _test();
      t.cards = makeCards(t, formatsFor(t.type).single);
      final id = t.cards.single.id;
      t.answer = 3;
      final again = rebuildCards(t);
      expect(again.single.id, id);
      expect(again.single.correct, 3);
    });
  });

  group('screen', () {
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
    }

    Future<void> show(WidgetTester tester, OwnNote note, {bool editing = false}) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      NotesStore.instance.set(const ReviewBox(dueToday: 0, total: 0, levels: [0, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: []));
      await tester.pumpWidget(MaterialApp(
          builder: (context, child) => RepaintBoundary(child: child),
          home: OwnNoteScreen(noteId: note.id, initial: note, startEditing: editing)));
      await tester.pumpAndSettle();
    }

    OwnNote note(List<OwnBlock> blocks) => OwnNote(id: 'n1', title: 'سقوط آزاد', subject: 'فیزیک', cover: 'preset:stars', blocks: blocks);

    testWidgets('reading: tapping a wrong option shows it red, the right one green, and the worked answer', (tester) async {
      await show(tester, note([_voice(), _test()]));
      expect(find.text('ویس'), findsOneWidget);
      expect(find.text('۱:۲۴'), findsOneWidget);
      expect(find.textContaining('پاسخ'), findsNothing, reason: 'the worked answer waits for a pick');
      await shoot(tester, 'voice-test-read');
      await tester.scrollUntilVisible(find.byKey(const ValueKey('own-test-option-2')), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('own-test-option-2')));
      await tester.pumpAndSettle();
      expect(find.text('جواب تو'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('own-test-option-1')), matching: find.byIcon(Icons.check_rounded)), findsOneWidget);
      expect(find.textContaining('پاسخ'), findsOneWidget);
      await shoot(tester, 'test-answered');
    });

    testWidgets('editing: the circle beside an option marks it right', (tester) async {
      final t = _test()..answer = null;
      final n = note([t]);
      await show(tester, n, editing: true);
      expect(find.text('دایره‌ی کنار جواب درست رو بزن'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('own-test-right-1')));
      await tester.pumpAndSettle();
      expect(t.answer, 1);
      expect(find.text('گزینه‌ها'), findsOneWidget);
      await shoot(tester, 'test-edit');
    });

    testWidgets('adding a voice: the recorder starts at once, the orange button puts it in the text', (tester) async {
      final mic = _Mic();
      OwnVoiceSheet.captureForTest = () => mic;
      String? uploaded;
      OwnVoiceSheet.uploadForTest = (bytes, name) async {
        uploaded = name;
        return (key: 'u1/new.m4a', url: 'https://x/u1/new.m4a');
      };
      addTearDown(() {
        OwnVoiceSheet.captureForTest = null;
        OwnVoiceSheet.uploadForTest = null;
      });
      final n = note([OwnBlock(type: OwnBlockType.p, text: 'مرحله دوم تنفس یاخته‌ای.')]);
      await show(tester, n, editing: true);
      // The voice goes where the caret is, from the bar over the keyboard.
      await tester.tap(find.text('مرحله دوم تنفس یاخته‌ای.'));
      await tester.pumpAndSettle();
      final field = tester.widgetList<EditableText>(find.byType(EditableText)).map((e) => e.controller).firstWhere((c) => c.text.startsWith('مرحله'));
      field.selection = TextSelection.collapsed(offset: field.text.length);
      await tester.tap(find.byKey(const ValueKey('tool-voice')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (final v in [0.2, 0.7, 0.4, 0.9, 0.5, 0.8, 0.3, 0.6]) {
        mic.level(v);
      }
      // The recorder counts real time; a clip must be a second long.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1150)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('بلند توضیح بده، انگار داری به یکی درس می‌دی.'), findsOneWidget);
      await shoot(tester, 'voice-recording');
      await tester.tap(find.byKey(const ValueKey('own-voice-stop')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(uploaded, 'voice.m4a');
      expect(n.blocks, hasLength(1), reason: 'no voice block: the voice is in the text');
      final v = n.blocks.single.inlineMedia.single as InlineVoice;
      expect(v.key, 'u1/new.m4a');
      expect(v.secs, 1);
      expect(v.wave, isNotEmpty);
      expect(n.blocks.single.text, startsWith('مرحله دوم تنفس یاخته‌ای. [[ویس ۰:۰۱|v:u1/new.m4a:1:'));
      await shoot(tester, 'voice-added');
      // Reading: a small pill in the line.
      await tester.tap(find.byKey(const ValueKey('own-done')));
      await tester.pumpAndSettle();
      expect(find.byType(InlineVoiceChip), findsOneWidget);
      expect(find.textContaining('[['), findsNothing);
      await shoot(tester, 'voice-read');
    });

    testWidgets('without premium, the 11th voice across all notes opens the lock, not the recorder', (tester) async {
      SharedPreferences.setMockInitialValues({});
      NotesStore.instance.attach(_Repo({
        'voice': const FreeCardLimit(used: 10, limit: 10),
        'image': const FreeCardLimit(used: 3, limit: 10),
      }), own: _Own());
      addTearDown(NotesStore.instance.clear);
      var opened = false;
      OwnVoiceSheet.captureForTest = () {
        opened = true;
        return _Mic();
      };
      addTearDown(() => OwnVoiceSheet.captureForTest = null);
      // This note has 2 of the 10; the other 8 are in other notes.
      final n = note([_voice(), _voice(), OwnBlock(type: OwnBlockType.p, text: 'متن')]);
      await show(tester, n, editing: true);
      await tester.tap(find.text('متن'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tool-voice')));
      await tester.pumpAndSettle();
      expect(find.text('۱۰ تا ویس رایگان شما پر شد'), findsOneWidget);
      expect(opened, isFalse);
      await shoot(tester, 'voice-limit');
      await tester.tap(find.text('باشه'));
      await tester.pumpAndSettle();
      // Deleting one of this note's voices makes room again.
      n.blocks.removeAt(0);
      expect(find.text('۱۰ تا ویس رایگان شما پر شد'), findsNothing);
    });

    testWidgets('without premium, the 21st block (not a heading or text) opens the lock; text still goes in', (tester) async {
      SharedPreferences.setMockInitialValues({});
      NotesStore.instance.attach(_Repo({'block': const FreeCardLimit(used: 20, limit: 20)}), own: _Own());
      addTearDown(NotesStore.instance.clear);
      // This note holds 1 of the 20 (the test); the other 19 are elsewhere.
      final n = note([OwnBlock(type: OwnBlockType.p, text: 'متن'), _test()]);
      await show(tester, n, editing: true);
      Future<void> add(String label) async {
        await tester.scrollUntilVisible(find.text('بلاک تازه'), 300, scrollable: find.byType(Scrollable).first);
        await tester.tap(find.text('بلاک تازه'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      await add('تعریف');
      expect(find.text('۲۰ تا بلاک رایگان شما پر شد'), findsOneWidget);
      expect(n.blocks.where((b) => b.type == OwnBlockType.def), isEmpty);
      await shoot(tester, 'block-limit');
      await tester.tap(find.text('باشه'));
      await tester.pumpAndSettle();
      await add('تیتر');
      expect(n.blocks.where((b) => b.type == OwnBlockType.h2), hasLength(1), reason: 'headings are always free');
      expect(find.text('۲۰ تا بلاک رایگان شما پر شد'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a paste with no room for lists brings them in as plain text', (tester) async {
      SharedPreferences.setMockInitialValues({});
      NotesStore.instance.attach(_Repo({'block': const FreeCardLimit(used: 20, limit: 20)}), own: _Own());
      addTearDown(NotesStore.instance.clear);
      final n = note([OwnBlock(type: OwnBlockType.p), _test()]);
      await show(tester, n, editing: true);
      await tester.enterText(find.byType(TextField).at(1), 'سه مرحله:\n- قندکافت\n- کربس');
      await tester.pumpAndSettle();
      expect(n.blocks.where((b) => b.type == OwnBlockType.ul), isEmpty);
      expect(n.blocks.where((b) => b.type == OwnBlockType.p).map((b) => b.text), contains('قندکافت\nکربس'));
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a save the server refuses over the voice limit takes out only the new voice', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final own = _Own();
      NotesStore.instance.attach(_Repo({'voice': const FreeCardLimit(used: 1, limit: 10)}), own: own);
      addTearDown(NotesStore.instance.clear);
      final n = note([_voice()]);
      await show(tester, n, editing: true);
      own.refuse = true;
      final fresh = OwnBlock(type: OwnBlockType.voice, audio: 'u1/late.m4a', secs: 3);
      final state = tester.state(find.byType(OwnNoteScreen)) as dynamic;
      n.blocks.add(fresh);
      state.setState(() {});
      // Typing anywhere starts the autosave.
      await tester.enterText(find.byType(TextField).last, 'ویس آخر');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(n.blocks.where((b) => b.type == OwnBlockType.voice).map((b) => b.audio), ['u1/ab.m4a']);
      expect(find.text('۱۰ تا ویس رایگان شما پر شد'), findsOneWidget);
    });
  });
}
