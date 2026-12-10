import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_math_fork/flutter_math.dart' show Math;
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';

import '../tasks/support/app_fonts.dart';

const _tex = r'$v_{\mathrm{av}}=\frac{\Delta x}{\Delta t}$';

ReviewItem _item(ReviewKind kind, {String front = '', String back = '', List<ReviewClozePart> cloze = const []}) => ReviewItem(
      id: kind.name,
      noteId: 'n',
      noteTitle: 'حرکت‌شناسی',
      source: ReviewSource.card,
      kind: kind,
      front: front,
      back: back,
      level: 2,
      intervals: const [60, 600, 86400 * 3, 86400 * 9],
      cloze: cloze,
    );

Future<void> _shot(WidgetTester tester, String name) async {
  const dir = String.fromEnvironment('SHOT_DIR');
  if (dir.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> _review(WidgetTester tester, ReviewItem it) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: RepaintBoundary(child: ReviewScreen(initialItems: [it]))));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => BoxArt.skipRise = true);
  setUpAll(loadAppFonts);

  test('a formula is one word when blanks are picked', () {
    final words = wordsOf(r'سرعت $v = \frac{a}{b}$ است');
    expect(words.map((w) => w.word).toList(), ['سرعت', r'$v = \frac{a}{b}$', 'است']);
    expect(wordsOf('یه جمله ساده').length, 3);
    // Tapping the formula hides all of it.
    final text = r'سرعت $v = \frac{a}{b}$ است';
    expect(picksFromWords(text, {1}), [r'$v = \frac{a}{b}$']);
  });

  test('cards of a formula block: name → formula, and blanks over the formula', () {
    final b = OwnBlock(type: OwnBlockType.key, text: _tex, sub: 'سرعت متوسط');
    final name = makeCards(b, formatByKey(b.type, 'name')!);
    expect(name, hasLength(1));
    expect(name.single.front, 'سرعت متوسط چیه؟');
    expect(name.single.back, _tex);

    final mixed = OwnBlock(type: OwnBlockType.key, text: 'سرعت متوسط برابر است با $_tex');
    final cloze = makeCards(mixed, formatsFor(mixed.type).first, picks: [_tex]);
    expect(cloze, hasLength(1));
    expect(cloze.single.cloze.where((p) => p.blank).single.text, _tex);
    expect(cloze.single.cloze.where((p) => !p.blank).map((p) => p.text).join(), 'سرعت متوسط برابر است با ');
  });

  testWidgets('review: a cloze with a formula blank is typeset in the sentence and the answer', (tester) async {
    await _review(
      tester,
      _item(ReviewKind.cloze, back: _tex, cloze: [
        const ReviewClozePart(text: 'سرعت متوسط برابر است با ', blank: false),
        const ReviewClozePart(text: _tex, blank: true),
        const ReviewClozePart(text: ' و یکایش m/s است.', blank: false),
      ]),
    );
    expect(find.textContaining(r'\frac', findRichText: true), findsNothing);
    await _shot(tester, 'cards-cloze-front');
    await tester.tap(find.text('نشونم بده'));
    await tester.pumpAndSettle();
    expect(find.textContaining(r'\frac', findRichText: true), findsNothing);
    expect(find.byType(Math), findsWidgets);
    await _shot(tester, 'cards-cloze-back');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('review: a formula in the sentence outside the blank is typeset too', (tester) async {
    await _review(
      tester,
      _item(ReviewKind.cloze, back: 'متر', cloze: [
        const ReviewClozePart(text: 'در رابطهٔ ', blank: false),
        const ReviewClozePart(text: r'$v=\frac{\Delta x}{\Delta t}$', blank: false),
        const ReviewClozePart(text: ' یکای جابه‌جایی ', blank: false),
        const ReviewClozePart(text: 'متر', blank: true),
        const ReviewClozePart(text: ' است.', blank: false),
      ]),
    );
    expect(find.textContaining(r'\frac', findRichText: true), findsNothing);
    expect(find.byType(Math), findsWidgets);
    await _shot(tester, 'cards-cloze-sentence');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('review: a basic card with a formula answer is typeset', (tester) async {
    await _review(tester, _item(ReviewKind.basic, front: 'سرعت متوسط چیه؟', back: _tex));
    await tester.tap(find.text('نشونم بده'));
    await tester.pumpAndSettle();
    expect(find.textContaining(r'\frac', findRichText: true), findsNothing);
    expect(find.byType(Math), findsWidgets);
    await _shot(tester, 'cards-basic-back');
    await tester.pump(const Duration(seconds: 1));
  });
}
