import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';

import '../tasks/support/app_fonts.dart';

const _triangle = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 200">
<rect width="300" height="200" fill="#fff"/>
<polygon points="30,170 250,170 250,30" fill="#eef1fd" stroke="#23232b" stroke-width="4" stroke-linejoin="round"/>
<path d="M236 170 V156 H250" fill="none" stroke="#6b6b72" stroke-width="2"/>
<path d="M66 170 A36 36 0 0 0 60 151" fill="none" stroke="#23232b" stroke-width="3"/>
<text x="74" y="160" font-size="18" font-family="Tahoma">α</text>
</svg>''';

/// Serves a queue and records ratings.
class _Repo implements NotesRepository {
  _Repo(this.items);

  final List<ReviewItem> items;
  final rated = <(String, int)>[];

  @override
  Future<List<ReviewItem>> reviewQueue({String? noteId, int limit = 50, bool hard = false, String? subject}) async => items;

  @override
  Future<int> rate(String id, int rating) async {
    rated.add((id, rating));
    return rating == 3 ? 3 : 1;
  }

  @override
  Future<ReviewBox> box() async => ReviewBox.empty;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// One note, with a card made from its steps.
class _Own implements OwnNotesRepository {
  @override
  Future<OwnNote> open(String id) async {
    final steps = OwnBlock(id: 's', type: OwnBlockType.steps, items: ['گلیکولیز: در سیتوپلاسم', 'کربس: در بسترهٔ میتوکندری', 'زنجیرهٔ الکترون: بیشترین ATP']);
    steps.cards = [OwnCard(id: 'card-2', format: 'each', kind: ReviewKind.basic, front: 'کربس کجا انجام می‌شود؟', back: 'در بسترهٔ میتوکندری')];
    return OwnNote(id: id, title: 'تنفس یاخته‌ای', blocks: [
      OwnBlock(type: OwnBlockType.def, term: 'تنفس یاخته‌ای', text: 'شکستن گلوکز و ساختن ATP'),
      OwnBlock(type: OwnBlockType.h2, text: 'سه مرحلهٔ اصلی'),
      steps,
    ]);
  }

  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late HttpServer server;
  setUpAll(() => BoxArt.skipRise = true);

  setUpAll(() async {
    await loadAppFonts();
    // Widget tests block the network; the occlusion picture comes from a tiny
    // local server instead.
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) {
      if (req.uri.path == '/missing.svg') {
        req.response.statusCode = HttpStatus.notFound;
        req.response.close();
        return;
      }
      req.response.headers.contentType = ContentType('image', 'svg+xml', charset: 'utf-8');
      req.response.write(_triangle);
      req.response.close();
    });
  });
  tearDownAll(() => server.close(force: true));

  ReviewItem item(ReviewKind kind,
          {String front = '',
          String back = '',
          List<String> accepted = const [],
          List<NoteOption> options = const [],
          int? correct,
          List<ReviewClozePart> cloze = const [],
          List<ReviewMask> masks = const [],
          String? image,
          String? note}) =>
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
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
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
    await tester.tap(find.text('دیدن جواب'));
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
    await tester.tap(find.text('بررسی جواب'));
    await tester.pumpAndSettle();
    expect(find.textContaining('آفرین، درست بود'), findsOneWidget);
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
    expect(find.text('اشکالی ندارد؛ آخر همین مرور دوباره می‌پرسیم.'), findsOneWidget);
    expect(find.text('جواب شما'), findsOneWidget);
    expect(find.text('چرا؟'), findsOneWidget);
    await shoot(tester, 'choice-back');
  });

  testWidgets('forgotten card comes back once at the end, as practice', (tester) async {
    final a = item(ReviewKind.basic, front: 'اولی', back: 'جواب اولی');
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: RepaintBoundary(child: ReviewScreen(initialItems: [a]))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('دیدن جواب'));
    await tester.pumpAndSettle();
    expect(find.text('فردا، و یک بار آخر همین مرور'), findsOneWidget);
    await shoot(tester, 'two-buttons');
    await tester.tap(find.text('یادم نبود'));
    await tester.pumpAndSettle();
    // The same card again, marked as practice.
    expect(find.text('اولی'), findsOneWidget);
    expect(find.text('یک بار دیگر، برای تمرین'), findsOneWidget);
    await tester.tap(find.text('دیدن جواب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('یادم نبود'));
    await tester.pumpAndSettle();
    // Not a third time: the session is over.
    expect(find.text('مرور امروز تمام شد'), findsOneWidget);
    expect(find.text('۰ از ۱'), findsOneWidget);
    expect(find.text('این کارت یادتان نبود'), findsOneWidget);
    await shoot(tester, 'done');
  });

  testWidgets('occlusion: masks over the picture', (tester) async {
    await show(
      tester,
      item(ReviewKind.occlusion, front: 'بخشی که علامت خورده چیه؟', back: 'ضلع مقابل', image: 'http://127.0.0.1:${server.port}/img/triangle.svg', masks: const [
        ReviewMask(x: 32, y: 78, w: 40, h: 12, target: false, label: 'ضلع مجاور'),
        ReviewMask(x: 78, y: 30, w: 12, h: 40, target: true, label: 'ضلع مقابل'),
        ReviewMask(x: 36, y: 36, w: 26, h: 14, target: false, label: 'وتر'),
      ]),
    );
    expect(find.byIcon(Icons.question_mark_rounded), findsOneWidget);
    await shoot(tester, 'occlusion-front');
    await tester.tap(find.text('دیدن جواب'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.question_mark_rounded), findsNothing);
    expect(find.text('ضلع مقابل'), findsOneWidget);
    await shoot(tester, 'occlusion-back');
  });

  // Each picture has its own address: a drawing loaded in one test never
  // arrives in the next one, whose clock is another.
  testWidgets('occlusion: a long answer on a thin label at the edge reads in full', (tester) async {
    const answer = 'پیراپوست شامل چوب پنبه، کامبیوم چوب پنبه‌ساز و پارانشیم';
    await show(
      tester,
      item(ReviewKind.occlusion, back: answer, image: 'http://127.0.0.1:${server.port}/img/edge.svg', masks: const [
        ReviewMask(x: 88, y: 1, w: 12, h: 4, target: true, label: answer),
        ReviewMask(x: 60, y: 1, w: 26, h: 4, target: false, label: 'وتر'),
      ]),
    );
    final picture = tester.getRect(find.byType(NoteImage));
    final mark = tester.getRect(find.ancestor(of: find.byIcon(Icons.question_mark_rounded), matching: find.byType(Container)).first);
    // The «؟» has room, and stays inside the picture.
    expect(mark.height, greaterThanOrEqualTo(20));
    expect(mark.top, greaterThanOrEqualTo(picture.top));
    expect(mark.right, lessThanOrEqualTo(picture.right + 0.01));
    await tester.tap(find.text('دیدن جواب'));
    await tester.pumpAndSettle();
    // Under the picture, not over it.
    expect(tester.getRect(find.text(answer)).top, greaterThanOrEqualTo(tester.getRect(find.byType(NoteImage)).bottom));
  });

  testWidgets('occlusion: several asked places keep their names inside the picture', (tester) async {
    await show(
      tester,
      item(ReviewKind.occlusion, back: 'ضلع مقابل، ضلع مجاور', image: 'http://127.0.0.1:${server.port}/img/several.svg', masks: const [
        ReviewMask(x: 90, y: 30, w: 10, h: 10, target: true, label: 'ضلع مقابل به زاویه'),
        ReviewMask(x: 0, y: 92, w: 10, h: 8, target: true, label: 'ضلع مجاور به زاویه'),
      ]),
    );
    await tester.tap(find.text('دیدن جواب'));
    await tester.pumpAndSettle();
    final picture = tester.getRect(find.byType(NoteImage));
    for (final name in ['ضلع مقابل به زاویه', 'ضلع مجاور به زاویه']) {
      final at = tester.getRect(find.text(name));
      expect(picture.contains(at.topLeft) && picture.contains(at.bottomRight), isTrue, reason: name);
    }
  });

  testWidgets('occlusion: a picture that does not open says so, with no masks over nothing', (tester) async {
    await show(
      tester,
      item(ReviewKind.occlusion, back: 'وتر', image: 'http://127.0.0.1:${server.port}/missing.svg', masks: const [ReviewMask(x: 10, y: 10, w: 20, h: 10, target: true, label: 'وتر')]),
    );
    expect(find.byIcon(Icons.question_mark_rounded), findsNothing);
    expect(find.text('عکس باز نشد. اینترنتت وصله؟'), findsOneWidget);
  });

  testWidgets('typed: a wrong answer shows what was written and the answer', (tester) async {
    await show(tester, item(ReviewKind.typed, front: 'سینوس ۳۰ درجه چنده؟', back: '۰٫۵', accepted: const ['0.5']));
    await tester.enterText(find.byType(TextField), '۰٫۳');
    await tester.pumpAndSettle();
    await tester.tap(find.text('بررسی جواب'));
    await tester.pumpAndSettle();
    expect(find.text('شما نوشتید'), findsOneWidget);
    expect(find.text('۰٫۳'), findsOneWidget);
    expect(find.text('جواب'), findsOneWidget);
    expect(find.text('اشکالی ندارد؛ آخر همین مرور دوباره می‌پرسیم.'), findsOneWidget);
    await shoot(tester, 'typed-wrong');
  });

  group('with a server', () {
    late _Repo repo;
    final a = item(ReviewKind.basic, front: 'اولی', back: 'جواب اولی');
    final b = ReviewItem(
        id: 'b',
        noteId: 'n',
        noteTitle: 'مثلثات دهم',
        source: ReviewSource.card,
        kind: ReviewKind.basic,
        front: 'دومی',
        back: 'جواب دومی',
        level: 1,
        intervals: const [60, 600, 86400 * 3, 86400 * 9]);

    Future<void> open(WidgetTester tester, List<ReviewItem> items) async {
      repo = _Repo(items);
      NotesStore.instance.attach(repo);
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: RepaintBoundary(child: ReviewScreen())));
      await tester.pumpAndSettle();
    }

    testWidgets('an answer waits out «برگردون», then goes to the server', (tester) async {
      await open(tester, [a, b]);
      await tester.tap(find.text('دیدن جواب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('یادم بود'));
      await tester.pumpAndSettle();
      expect(find.text('دومی'), findsOneWidget);
      expect(find.text('برگرداندن'), findsOneWidget);
      expect(repo.rated, isEmpty);
      await shoot(tester, 'undo');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(repo.rated, [('basic', 3)]);
      expect(find.text('برگرداندن'), findsNothing);
    });

    testWidgets('«برگردون» takes the answer back; it is never sent', (tester) async {
      await open(tester, [a, b]);
      await tester.tap(find.text('دیدن جواب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('یادم نبود'));
      await tester.pumpAndSettle();
      expect(find.text('+۱ دوباره'), findsOneWidget);
      await tester.tap(find.text('برگرداندن'));
      await tester.pumpAndSettle();
      // The same card, answer side up, and the practice copy is gone.
      expect(find.text('جواب اولی'), findsOneWidget);
      expect(find.text('+۱ دوباره'), findsNothing);
      expect(find.text('۱ از ۲'), findsOneWidget);
      await tester.tap(find.text('یادم بود'));
      await tester.pumpAndSettle();
      // The next answer makes the one before final.
      await tester.tap(find.text('دیدن جواب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('یادم بود'));
      await tester.pumpAndSettle();
      expect(repo.rated, [('basic', 3), ('b', 3)]);
      expect(find.text('مرور امروز تمام شد'), findsOneWidget);
      expect(find.text('۲ کارت به خانهٔ بعد رفتند'), findsOneWidget);
    });

    testWidgets('the end lists the missed cards; each opens its note, and one more round is only practice', (tester) async {
      ReviewItem own(String id, String front) => ReviewItem(
          id: id,
          noteId: 'n',
          noteTitle: 'تنفس یاخته‌ای',
          source: ReviewSource.card,
          front: front,
          back: 'جواب $id',
          level: 2,
          intervals: const [60, 600, 86400 * 3, 86400 * 9],
          itemKey: 'card-$id',
          ownNote: true,
          linked: true);
      await open(tester, [for (var i = 0; i < 9; i++) own('$i', i == 2 ? 'کربس کجا انجام می‌شود؟' : 'سؤال شمارهٔ $i')]);
      NotesStore.instance.attach(repo, own: _Own());
      for (var i = 0; i < 9; i++) {
        await tester.tap(find.text('دیدن جواب'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(i == 2 || i == 5 ? 'یادم نبود' : 'یادم بود').first);
        await tester.pumpAndSettle();
      }
      // In the middle of the review: the note opens over it, and back is
      // the same card.
      expect(find.text('یک بار دیگر، برای تمرین'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('بیشتر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('این کارت در جزوه'));
      await tester.pumpAndSettle();
      expect(find.text('برگشت به مرور'), findsOneWidget);
      expect(find.textContaining('در بسترهٔ میتوکندری', findRichText: true), findsOneWidget);
      await shoot(tester, 'in-note');
      await tester.tap(find.text('برگشت به مرور'));
      await tester.pumpAndSettle();
      expect(find.text('کربس کجا انجام می‌شود؟'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('دیدن جواب'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('یادم بود').first);
        await tester.pumpAndSettle();
      }
      expect(find.text('۷ از ۹'), findsOneWidget);
      expect(find.text('این ۲ کارت یادتان نبود'), findsOneWidget);
      expect(find.text('دیدن در جزوه'), findsNWidgets(2));
      await shoot(tester, 'done-missed');
      await tester.tap(find.text('دیدن در جزوه').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('برگشت به مرور'));
      await tester.pumpAndSettle();
      expect(find.text('۷ از ۹'), findsOneWidget);

      final sent = repo.rated.length;
      expect(sent, 9);
      await tester.tap(find.text('یک دور دیگر، ۲ کارت'));
      await tester.pumpAndSettle();
      expect(find.text('فقط تمرین'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('دیدن جواب'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('یادم بود').first);
        await tester.pumpAndSettle();
      }
      expect(find.text('۲ از ۲'), findsOneWidget);
      expect(find.textContaining('یک دور دیگر'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      expect(repo.rated, hasLength(sent), reason: 'practice never moves a card');
    });

    testWidgets('swiping a flipped card right is «یادم بود», left «یادم نبود»', (tester) async {
      await open(tester, [a, b]);
      await tester.tap(find.text('اولی'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('جواب اولی'), const Offset(-260, 0));
      await tester.pumpAndSettle();
      expect(find.text('دومی'), findsOneWidget);
      expect(find.text('یادتان نبود؛ فردا دوباره می‌آید'), findsOneWidget);
      await tester.tap(find.text('دومی'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('جواب دومی'), const Offset(260, 0));
      await tester.pumpAndSettle();
      // The practice copy of the first card.
      expect(find.text('یک بار دیگر، برای تمرین'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(repo.rated, [('basic', 1), ('b', 3)]);
    });

    testWidgets('keyboard: space shows, 1 and 2 answer', (tester) async {
      await open(tester, [a, b]);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('جواب اولی'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.pumpAndSettle();
      expect(find.text('دومی'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(repo.rated, [('basic', 3), ('b', 1)]);
    });

    testWidgets('«⋯» offers the note and a report; own notes have no report', (tester) async {
      final own = ReviewItem(
          id: 'o',
          noteId: 'n',
          noteTitle: 'جزوه خودم',
          source: ReviewSource.card,
          kind: ReviewKind.basic,
          front: 'سومی',
          back: 'جواب سومی',
          level: 1,
          intervals: const [60, 600, 86400, 86400],
          ownNote: true);
      await open(tester, [a, own]);
      await tester.tap(find.bySemanticsLabel('بیشتر'));
      await tester.pumpAndSettle();
      expect(find.text('این کارت در جزوه'), findsOneWidget);
      expect(find.text('اشکال دارد؟ گزارش بدهید'), findsOneWidget);
      await shoot(tester, 'menu');
      Navigator.of(tester.element(find.text('این کارت در جزوه'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('دیدن جواب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('یادم بود'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('بیشتر'));
      await tester.pumpAndSettle();
      expect(find.text('این کارت در جزوه'), findsOneWidget);
      expect(find.text('اشکال دارد؟ گزارش بدهید'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
