import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/features/notes/inline_media.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_inline.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import '../tasks/support/app_fonts.dart';

/// Voices and photos inside the text, like formulas.
const _voice = InlineVoice('u1/a.m4a', secs: 12, wave: [10, 50, 90, 30]);
const _photo = InlinePhoto('u1/p.jpg');

class _Repo implements NotesRepository {
  @override
  Future<Map<String, FreeCardLimit>> freeCardLimits() async => const {};
  @override
  Future<Map<String, FreeCardLimit>> ownMediaLimits() async => const {};
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Own implements OwnNotesRepository {
  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async {}
  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}
  @override
  Future<Map<String, OwnCardState>> cardStates(String id) async => throw Exception('no such field');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadAppFonts);

  test('a token says what it is, and reads back the same', () {
    expect(_voice.token, startsWith('[[ویس ۰:۱۲|v:u1/a.m4a:12:'));
    expect(_photo.token, '[[عکس|p:u1/p.jpg:i]]');
    expect(_photo.withBlock(true).token, '[[عکس|p:u1/p.jpg:b]]');
    final text = 'گلیکولیز ${_voice.token} در سیتوپلاسم ${_photo.withBlock(true).token}';
    final media = inlineMediaIn(text);
    expect(media, hasLength(2));
    final v = media.first as InlineVoice;
    expect((v.key, v.secs, v.wave.length), ('u1/a.m4a', 12, 4));
    expect((media.last as InlinePhoto).block, isTrue);
    expect(withoutInlineMedia(text), 'گلیکولیز در سیتوپلاسم');
    // Not tokens: plain brackets stay text.
    expect(inlineMediaIn('[[سلام]] و [[عکس|q:x:i]]'), isEmpty);
  });

  test('cards never show a token; a voice plays on the back, a photo takes boxes', () {
    final b = OwnBlock(type: OwnBlockType.def, term: 'گلیکولیز', text: 'شکستن گلوکز ${_voice.token} ${_photo.token}');
    final card = makeCards(b, formatsFor(b.type).first).single;
    expect(card.front, 'گلیکولیز یعنی چی؟');
    expect(card.back, 'شکستن گلوکز');
    expect(card.audio, 'u1/a.m4a');
    // The photo inside the text can be covered, like a photo block.
    expect(usableFormats(b).map((f) => f.key), contains('boxes'));
    expect(b.picture, 'u1/p.jpg');
    final boxes = makeCards(b, formatByKey(b.type, 'boxes')!, boxes: [const ReviewMask(x: 10, y: 10, w: 20, h: 20, label: 'هسته', target: true)]);
    expect(boxes.single.image, 'u1/p.jpg');
    // Without a photo, no boxes.
    expect(usableFormats(OwnBlock(type: OwnBlockType.p, text: 'فقط متن')).map((f) => f.key), isNot(contains('boxes')));
  });

  test('in the field a voice or photo is one piece', () {
    final c = KitTextController(text: 'الف ${_photo.token} ب');
    final start = 'الف '.length, end = start + _photo.token.length;
    // A tap inside it selects all of it.
    c.selection = TextSelection.collapsed(offset: start + 5);
    expect(c.selection, TextSelection(baseOffset: start, extentOffset: end));
    expect(c.selectedMedia?.media, isA<InlinePhoto>());
    // Its mode changes in place and it stays selected.
    c.setMedia(c.selectedMedia!.range, _photo.withBlock(true));
    expect(c.text, 'الف ${_photo.withBlock(true).token} ب');
    expect(c.selectedMedia, isNotNull);
    // A backspace right after it takes all of it.
    final after = 'الف ${_photo.withBlock(true).token}'.length;
    c.value = TextEditingValue(text: c.text.replaceRange(after - 1, after, ''), selection: TextSelection.collapsed(offset: after - 1));
    expect(c.text, 'الف  ب');
    // Put at the caret, apart from the words.
    final d = KitTextController(text: 'الفب')..selection = const TextSelection.collapsed(offset: 2);
    d.putMedia(_voice);
    expect(d.text, 'ال ${_voice.token} فب');
  });

  group('screen', () {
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
      File('$dir/inline-$name.png').writeAsBytesSync(bytes!);
    }

    OwnNote note() => OwnNote(id: 'n1', title: 'تنفس یاخته‌ای', subject: 'زیست', blocks: [
          OwnBlock(type: OwnBlockType.p, text: 'خلاصهٔ خودم برای امتحان دی.'),
          OwnBlock(
              type: OwnBlockType.def,
              term: 'میتوکندری',
              text: 'اندامکی دوغشایی است که کربس در آن انجام می‌شود. ${_photo.withBlock(true).token} غشای داخلی چین‌خورده است ${_voice.token}'),
          OwnBlock(type: OwnBlockType.steps, items: ['گلیکولیز: در سیتوپلاسم', 'کربس: در بستره ${_photo.token} میتوکندری']),
        ]);

    Future<void> show(WidgetTester tester, OwnNote n, {bool editing = false}) async {
      // Shots load the photos for real; their test addresses never load.
      final before = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.library == 'image resource service') return;
        before?.call(d);
      };
      addTearDown(() => FlutterError.onError = before);
      SharedPreferences.setMockInitialValues({'own_card_swipe_hint_seen': true});
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      NotesStore.instance.attach(_Repo(), own: _Own());
      addTearDown(NotesStore.instance.clear);
      NotesStore.instance.set(const ReviewBox(dueToday: 0, total: 0, levels: [0, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: []));
      await tester.pumpWidget(MaterialApp(
          builder: (context, child) => RepaintBoundary(child: child),
          home: OwnNoteScreen(noteId: n.id, initial: n, startEditing: editing)));
      await tester.pumpAndSettle();
    }

    testWidgets('reading: a voice pill, a photo on its own line, a small photo in the line', (tester) async {
      await show(tester, note());
      expect(find.byType(InlineVoiceChip), findsOneWidget);
      expect(find.byType(InlinePhotoBlock), findsOneWidget);
      expect(find.byType(InlinePhotoThumb), findsOneWidget);
      expect(find.textContaining('[[', findRichText: true), findsNothing);
      // The page is grid paper; a block not in the box has no card mark.
      expect(find.byKey(const ValueKey('paper-plain')), findsNothing);
      expect(find.bySemanticsLabel('کارت از این بخش'), findsNothing);
      await shoot(tester, 'read');
      // A tap on the small photo opens it big.
      await tester.tap(find.byType(InlinePhotoThumb));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-viewer-close')), findsOneWidget);
      await shoot(tester, 'viewer');
      await tester.tap(find.byKey(const ValueKey('photo-viewer-close')));
      await tester.pumpAndSettle();
    });

    testWidgets('writing: the text shows the voice chip and the photos themselves; a tap on a photo selects it', (tester) async {
      final n = note();
      await show(tester, n, editing: true);
      expect(find.byType(InlineMediaInField), findsNWidgets(3));
      expect(find.byType(InlineVoiceChip), findsOneWidget);
      expect(find.byType(InlinePhotoBlock), findsOneWidget);
      expect(find.byType(InlinePhotoThumb), findsOneWidget);
      await shoot(tester, 'write');
      final thumb = find.ancestor(of: find.byType(InlinePhotoThumb), matching: find.byType(InlineMediaInField));
      await tester.tap(thumb, warnIfMissed: false); // the field under it takes the tap
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-inline')), findsOneWidget);
      expect(tester.widget<InlineMediaInField>(thumb).selected, isTrue);
      await shoot(tester, 'write-picked');
    });

    testWidgets('writing: plain paper, «تمام»; a photo tapped in the text gets «داخل متن | بلاک | حذف»', (tester) async {
      final n = note();
      await show(tester, n, editing: true);
      expect(find.byKey(const ValueKey('paper-plain')), findsOneWidget);
      expect(find.byKey(const ValueKey('own-done')), findsOneWidget);
      expect(find.text('در حال نوشتن'), findsOneWidget);
      expect(find.bySemanticsLabel('کارت از این بخش'), findsNothing);
      final steps = n.blocks[2];
      final field = tester
          .widgetList<EditableText>(find.byType(EditableText))
          .map((e) => e.controller)
          .firstWhere((c) => c.text.contains('در بستره')) as KitTextController;
      await tester.tap(find.byWidgetPredicate((w) => w is EditableText && identical(w.controller, field)));
      await tester.pumpAndSettle();
      final at = field.text.indexOf('[[');
      field.selection = TextSelection.collapsed(offset: at + 3);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-inline')), findsOneWidget);
      expect(find.byKey(const ValueKey('photo-block')), findsOneWidget);
      await shoot(tester, 'photo-picked');
      await tester.tap(find.byKey(const ValueKey('photo-block')));
      await tester.pumpAndSettle();
      expect((steps.inlineMedia.single as InlinePhoto).block, isTrue);
      await tester.tap(find.byKey(const ValueKey('media-delete')));
      await tester.pumpAndSettle();
      expect(steps.inlineMedia, isEmpty);
      expect(find.byKey(const ValueKey('tool-photo')), findsOneWidget, reason: 'back to the usual tools');
    });
  });
}
