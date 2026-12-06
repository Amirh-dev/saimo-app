import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';

import '../tasks/support/app_fonts.dart';

/// Long press on an own note on the shelf: edit, name and cover, delete.

class _FakeRepo implements NotesRepository {
  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => [];

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeOwn implements OwnNotesRepository {
  final notes = <OwnNote>[
    OwnNote(id: 'o1', title: 'تنفس یاخته‌ای', subject: 'زیست', cover: 'preset:stars', cardCount: 6),
    OwnNote(id: 'o2', title: 'لغت‌های درس ۳', subject: 'عربی', cover: 'preset:waves'),
  ];
  final deleted = <String>[];
  final saved = <OwnNote>[];

  @override
  Future<List<OwnNote>> list() async => [for (final n in notes) OwnNote(id: n.id, title: n.title, subject: n.subject, cover: n.cover, cardCount: n.cardCount)];

  @override
  Future<OwnNote> open(String id) async {
    final n = notes.firstWhere((n) => n.id == id);
    return OwnNote(id: n.id, title: n.title, subject: n.subject, cover: n.cover, cardCount: n.cardCount, blocks: [OwnBlock(type: OwnBlockType.p, text: 'متن جزوه')]);
  }

  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async {
    saved.add(note);
    final i = notes.indexWhere((n) => n.id == note.id);
    notes[i] = note;
  }

  @override
  Future<void> delete(String id) async {
    deleted.add(id);
    notes.removeWhere((n) => n.id == id);
  }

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
    File('$dir/shelf-$name.png').writeAsBytesSync(bytes!);
  }

  Future<_FakeOwn> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final own = _FakeOwn();
    NotesStore.instance.attach(_FakeRepo(), own: own);
    await tester.pumpWidget(const RepaintBoundary(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: AppTabsShell(tabs: [NotesScreen()], titles: null))),
    ));
    await tester.pumpAndSettle();
    return own;
  }

  testWidgets('long press opens the actions', (tester) async {
    await show(tester);
    await tester.longPress(find.text('تنفس یاخته‌ای').last);
    await tester.pumpAndSettle();
    expect(find.text('ویرایش جزوه'), findsOneWidget);
    expect(find.text('اسم و جلد'), findsOneWidget);
    expect(find.text('پاک کردن'), findsOneWidget);
    await shoot(tester, 'actions');
  });

  testWidgets('delete leaves an empty place with undo, undo brings it back', (tester) async {
    final own = await show(tester);
    await tester.longPress(find.text('تنفس یاخته‌ای').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاک کردن'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    // The cover is gone; only the crossed-out caption stays, with undo.
    expect(find.text('تنفس یاخته‌ای'), findsOneWidget);
    expect(find.text('پاک شد با ۶ کارتش'), findsOneWidget);
    expect(find.text('۱ تا'), findsOneWidget);
    await shoot(tester, 'undo');

    await tester.tap(find.text('برگردون'));
    await tester.pumpAndSettle();
    expect(find.text('تنفس یاخته‌ای'), findsNWidgets(2));
    expect(find.text('۲ تا'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(own.deleted, isEmpty);
  });

  testWidgets('delete goes to the server once the bar closes', (tester) async {
    final own = await show(tester);
    await tester.longPress(find.text('لغت‌های درس ۳').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاک کردن'));
    await tester.pump(const Duration(seconds: 1));
    expect(own.deleted, isEmpty);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(own.deleted, ['o2']);
    expect(find.text('لغت‌های درس ۳'), findsNothing);
    expect(find.text('تنفس یاخته‌ای'), findsWidgets);
  });

  testWidgets('leaving the shelf while waiting still deletes', (tester) async {
    final own = await show(tester);
    await tester.longPress(find.text('تنفس یاخته‌ای').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاک کردن'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(own.deleted, ['o1']);
  });

  testWidgets('message looks', (tester) async {
    await show(tester);
    final ctx = tester.element(find.byType(NotesScreen));
    showReToast(ctx, 'تسک با موفقیت ذخیره شد', ReToastType.success);
    showUndoBar(ctx, title: 'تعریف پاک شد', sub: '۲ کارتش هم از جعبه رفت', action: 'برگردون', onAction: () {});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await shoot(tester, 'messages');
    showReToast(ctx, 'ذخیره ناموفق بود. دوباره امتحان کن.', ReToastType.error);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await shoot(tester, 'error');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('name and cover saves the note with its blocks', (tester) async {
    final own = await show(tester);
    await tester.longPress(find.text('تنفس یاخته‌ای').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('اسم و جلد'));
    await tester.pumpAndSettle();
    expect(find.text('ذخیره'), findsOneWidget);
    await shoot(tester, 'details');

    await tester.enterText(find.byType(TextField), 'تنفس، خلاصه');
    await tester.tap(find.text('شیمی'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذخیره'));
    await tester.pumpAndSettle();

    expect(own.saved, hasLength(1));
    final s = own.saved.single;
    expect(s.title, 'تنفس، خلاصه');
    expect(s.subject, 'شیمی');
    expect(s.cover, 'preset:stars');
    expect(s.blocks.single.text, 'متن جزوه'); // the note's text survives
    expect(find.text('تنفس، خلاصه'), findsWidgets);
  });
}
