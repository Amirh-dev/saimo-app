import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/note_test_screen.dart';

import '../tasks/support/app_fonts.dart';

const _options = [NoteOption(text: 'گلیکولیز'), NoteOption(text: 'چرخه کربس'), NoteOption(text: 'زنجیره انتقال الکترون'), NoteOption(text: 'تخمیر')];

const _q1 = NoteQuestion(
  key: 'q1',
  typed: false,
  text: 'بیشترین ATP در تنفس هوازی در کدام مرحله ساخته می‌شود؟',
  options: _options,
  sourceLabel: 'کنکور ۱۴۰۲، تجربی داخل',
  difficulty: NoteDifficulty.hard,
);
const _q2 = NoteQuestion(key: 'q2', typed: false, text: 'کدام مرحله در سیتوپلاسم انجام می‌شود؟', options: _options, difficulty: NoteDifficulty.easy);
const _q3 = NoteQuestion(key: 'q3', typed: false, text: 'در تخمیر الکلی کدام گاز آزاد می‌شود؟', options: _options);

class _FakeRepo implements NotesRepository {
  @override
  Future<NoteTest> test(String noteId, NoteTestKind kind) async => const NoteTest(kind: NoteTestKind.exam, questions: [_q1, _q2, _q3], minutes: 0);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

NoteDetail _detail() => NoteDetail.fromJson({
      'note': {'id': 'n1', 'code': 'N-1', 'title': 'آزمون فصل ۵', 'subject': 'زیست', 'grade': 12, 'priceToman': 0, 'sectionCount': 0, 'questionCount': 3, 'cardCount': 0, 'owned': true},
      'sections': [],
      'pretestCount': 0, 'examCount': 3, 'examMinutes': 0, 'practiceCount': 0, 'hasRecap': false,
    });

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
    File('$dir/qmeta-$name.png').writeAsBytesSync(bytes!);
    debugDisableShadows = true;
  }

  Future<void> show(WidgetTester tester, Widget page, {double height = 844}) async {
    tester.view.physicalSize = Size(390 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    if (const String.fromEnvironment('SHOT_DIR').isNotEmpty) debugDisableShadows = false;
    await tester.pumpWidget(MaterialApp(home: RepaintBoundary(child: Directionality(textDirection: TextDirection.rtl, child: page))));
    await tester.pumpAndSettle();
  }

  testWidgets('the exam shows the source, not the difficulty', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    await show(tester, NoteTestScreen(detail: _detail(), kind: NoteTestKind.exam));
    expect(find.text('کنکور ۱۴۰۲، تجربی داخل'), findsOneWidget);
    expect(find.text('سخت'), findsNothing);
    await shoot(tester, 'exam');
  });

  testWidgets('the result shows source and difficulty when set', (tester) async {
    NotesStore.instance.attach(_FakeRepo());
    NoteAnswerResult item(NoteQuestion q, bool correct) => NoteAnswerResult(
          question: q,
          correct: correct,
          skipped: false,
          choice: correct ? 2 : 0,
          correctChoice: 2,
          answerLabel: correct ? 'زنجیره انتقال الکترون' : 'گلیکولیز',
          correctLabel: 'زنجیره انتقال الکترون',
          explanation: 'بیشتر ATP با ATP ساز غشای داخلی میتوکندری ساخته می‌شه.',
          inBox: false,
        );
    final result = NoteRunResult(kind: NoteTestKind.exam, correct: 2, wrong: 1, skipped: 0, durationSeconds: 140, items: [item(_q1, false), item(_q2, true), item(_q3, true)]);
    await show(tester, NoteResultScreen(detail: _detail(), result: result), height: 1200);
    expect(find.text('سخت'), findsOneWidget);
    expect(find.text('کنکور ۱۴۰۲، تجربی داخل'), findsOneWidget);
    await shoot(tester, 'result');
  });
}
