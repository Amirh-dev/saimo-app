import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';

import '../tasks/support/app_fonts.dart';

const _triangle = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 200">
<rect width="300" height="200" fill="#fff"/>
<polygon points="30,170 250,170 250,30" fill="#eef1fd" stroke="#23232b" stroke-width="4" stroke-linejoin="round"/>
<path d="M236 170 V156 H250" fill="none" stroke="#6b6b72" stroke-width="2"/>
<path d="M66 170 A36 36 0 0 0 60 151" fill="none" stroke="#23232b" stroke-width="3"/>
<text x="74" y="160" font-size="18" font-family="Tahoma">α</text>
</svg>''';

void main() {
  late HttpServer server;

  setUpAll(() async {
    await loadAppFonts();
    // Widget tests block the network; the occlusion picture comes from a tiny
    // local server instead.
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) {
      req.response.headers.contentType = ContentType('image', 'svg+xml', charset: 'utf-8');
      req.response.write(_triangle);
      req.response.close();
    });
  });
  tearDownAll(() => server.close(force: true));

  ReviewItem item(ReviewKind kind, {String front = '', String back = '', List<String> accepted = const [], List<NoteOption> options = const [], int? correct, List<ReviewClozePart> cloze = const [], List<ReviewMask> masks = const [], String? image, String? note}) =>
      ReviewItem(
        id: kind.name,
        noteId: 'n',
        noteTitle: 'مثلثات دهم',
        source: kind == ReviewKind.choice ? ReviewSource.question : ReviewSource.card,
        kind: kind,
        front: front,
        back: back,
        level: 2,
        intervals: const [60, 600, 86400 * 3, 86400 * 9],
        accepted: accepted,
        options: options,
        correctChoice: correct,
        cloze: cloze,
        masks: masks,
        frontImageUrl: image,
        backNote: note,
      );

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/review-$name.png').writeAsBytesSync(bytes!);
  }

  Future<void> show(WidgetTester tester, ReviewItem it) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: RepaintBoundary(child: ReviewScreen(initialItems: [it]))));
    // The picture is fetched, then flutter_svg parses it off the test clock.
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  test('typed answers are folded like the server does', () {
    expect(normalizeAnswer(' ۱/۲ '), '1.2');
    expect(normalizeAnswer('آنزيم‌ها'), normalizeAnswer('انزیمها'));
    final it = item(ReviewKind.typed, accepted: const ['1/2', 'نیم']);
    expect(it.checkTyped('۱٫۲'), isTrue);
    expect(it.checkTyped('نيم'), isTrue);
    expect(it.checkTyped('۲'), isFalse);
  });

  testWidgets('cloze: blanks hidden, then shown', (tester) async {
    await show(
      tester,
      item(ReviewKind.cloze, back: 'وتر', cloze: const [
        ReviewClozePart(text: 'سینوس هر زاویه، ضلع مقابل تقسیم بر ', blank: false),
        ReviewClozePart(text: 'وتر', blank: true, hint: 'کدوم ضلع؟'),
        ReviewClozePart(text: ' است.', blank: false),
      ]),
    );
    // A blank is only a blank: no hint, and the answer stays hidden.
    expect(find.textContaining('کدوم ضلع؟', findRichText: true), findsNothing);
    expect(find.textContaining('وتر', findRichText: true), findsNothing);
    await shoot(tester, 'cloze-front');
    await tester.tap(find.text('نشونم بده'));
    await tester.pumpAndSettle();
    expect(find.textContaining('وتر', findRichText: true), findsWidgets);
    expect(find.text('یادم نبود'), findsOneWidget);
    await shoot(tester, 'cloze-back');
  });

  testWidgets('typed: checks the answer', (tester) async {
    await show(tester, item(ReviewKind.typed, front: 'sin ۳۰° چنده؟', back: '۱/۲', accepted: const ['1/2', '0.5', 'نیم']));
    await tester.enterText(find.byType(TextField), '۰٫۵');
    await tester.pumpAndSettle();
    await shoot(tester, 'typed-front');
    await tester.tap(find.text('بررسی کن'));
    await tester.pumpAndSettle();
    expect(find.text('آفرین، درسته!'), findsOneWidget);
    await shoot(tester, 'typed-back');
  });

  testWidgets('choice: options, right and wrong', (tester) async {
    await show(
      tester,
      item(ReviewKind.choice,
          front: 'کسینوس زاویه α برابر ۴/۵ و وتر ۱۵ است. ضلع مجاور α چند است؟',
          back: 'گزینه ۳، ۱۲',
          options: const [NoteOption(text: '۹'), NoteOption(text: '۶'), NoteOption(text: '۱۲'), NoteOption(text: '۱۰')],
          correct: 2,
          note: 'مجاور ÷ ۱۵ = ۴/۵، پس ضلع مجاور ۱۲ است. ۹ ضلع مقابل است.'),
    );
    await shoot(tester, 'choice-front');
    await tester.tap(find.text('۹'));
    await tester.pumpAndSettle();
    // Choice cards grade themselves: a wrong pick is «یادم نبود».
    expect(find.text('یادم نبود'), findsNothing);
    expect(find.text('اشکال نداره؛ آخر مرور دوباره می‌پرسیم.'), findsOneWidget);
    await shoot(tester, 'choice-back');
  });

  testWidgets('forgotten card comes back once at the end, as practice', (tester) async {
    final a = item(ReviewKind.basic, front: 'اولی', back: 'جواب اولی');
    await tester.pumpWidget(MaterialApp(home: RepaintBoundary(child: ReviewScreen(initialItems: [a]))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('نشونم بده'));
    await tester.pumpAndSettle();
    expect(find.text('آخر همین مرور دوباره میاد'), findsOneWidget);
    await shoot(tester, 'two-buttons');
    await tester.tap(find.text('یادم نبود'));
    await tester.pumpAndSettle();
    // The same card again, marked as practice.
    expect(find.text('اولی'), findsOneWidget);
    expect(find.text('یه بار دیگه، برای تمرین'), findsOneWidget);
    await tester.tap(find.text('نشونم بده'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('یادم نبود'));
    await tester.pumpAndSettle();
    // Not a third time: the session is over.
    expect(find.text('مرور امروز تموم شد'), findsOneWidget);
    expect(find.text('دوباره دیدی'), findsOneWidget);
    await shoot(tester, 'done');
  });

  testWidgets('occlusion: masks over the picture', (tester) async {
    await show(
      tester,
      item(ReviewKind.occlusion,
          front: 'بخشی که علامت خورده چیه؟',
          back: 'ضلع مقابل',
          image: 'http://127.0.0.1:${server.port}/img/triangle.svg',
          masks: const [
            ReviewMask(x: 32, y: 78, w: 40, h: 12, target: false, label: 'ضلع مجاور'),
            ReviewMask(x: 78, y: 30, w: 12, h: 40, target: true, label: 'ضلع مقابل'),
            ReviewMask(x: 36, y: 36, w: 26, h: 14, target: false, label: 'وتر'),
          ]),
    );
    expect(find.byIcon(Icons.question_mark_rounded), findsOneWidget);
    await shoot(tester, 'occlusion-front');
    await tester.tap(find.text('نشونم بده'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.question_mark_rounded), findsNothing);
    expect(find.text('ضلع مقابل'), findsOneWidget);
    await shoot(tester, 'occlusion-back');
  });
}
