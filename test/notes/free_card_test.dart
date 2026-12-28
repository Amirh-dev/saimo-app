import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/deck_picker.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/notes/own/formula_sheet.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';

import '../tasks/support/app_fonts.dart';

/// Free cards: the «+ کارت» button, the sheet's three kinds, making several
/// in a row with undo, and free decks by subject in the flashcards tab.

class _FakeRepo implements NotesRepository {
  final made = <Map<String, dynamic>>[];
  final deleted = <String>[];

  @override
  Future<ReviewItem> createFreeCard(CardDraft draft) async {
    made.add(draft.toJson());
    return ReviewItem.fromJson({'id': 'f${made.length}', 'noteID': freeDeckId, 'front': '', 'back': ''});
  }

  @override
  Future<int> deleteReviewCards(List<String> ids) async {
    deleted.addAll(ids);
    return ids.length;
  }

  @override
  Future<List<ReviewItem>> reviewCards({String? noteId}) async => [
        for (final (i, (deck, q, a)) in const [
          ('زیست', 'گویچه‌های قرمز کجا ساخته می‌شوند؟', 'مغز استخوان'),
          ('زیست', 'کدام هورمون ساخت گویچهٔ قرمز را زیاد می‌کند؟', 'اریتروپویتین'),
          ('فیزیک', 'یکای نیرو چیست؟', 'نیوتون'),
        ].indexed)
          ReviewItem.fromJson({'id': 'k$i', 'noteID': freeDeckId, 'source': 'FREE', 'subject': deck, 'front': q, 'back': a}),
      ];

  @override
  Future<List<String>> subjects() async => ['فیزیک', 'زیست', 'شیمی', 'ریاضی'];

  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => [];

  @override
  Future<List<StoreNote>> myDecks() async => [];

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _box = ReviewBox(
  dueToday: 7,
  total: 48,
  levels: [12, 10, 10, 6, 10],
  streakDays: 3,
  reviewedToday: 0,
  forecast: [7, 3, 2, 0, 0, 0, 0],
  notes: [
    ReviewBoxNote(noteId: 'n1', title: 'حرکت بر خط راست', subject: 'فیزیک', total: 34, due: 4, levels: [4, 10, 10, 4, 6]),
    ReviewBoxNote(noteId: freeDeckId, title: 'کارت‌های آزاد', subject: 'فیزیک', total: 9, due: 2, levels: [3, 0, 0, 2, 4]),
    ReviewBoxNote(noteId: freeDeckId, title: 'کارت‌های آزاد', subject: 'زیست', total: 5, due: 1, levels: [1, 0, 0, 2, 2]),
  ],
);

void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => BoxArt.skipRise = true);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/free-$name.png').writeAsBytesSync(bytes!);
  }

  Future<_FakeRepo> show(WidgetTester tester, Widget page, {double height = 844}) async {
    tester.view.physicalSize = Size(390 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repo = _FakeRepo();
    NotesStore.instance.attach(repo);
    NotesStore.instance.set(_box);
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => RepaintBoundary(child: child!),
      home: Directionality(textDirection: TextDirection.rtl, child: page),
    ));
    await tester.pumpAndSettle();
    return repo;
  }

  Future<_FakeRepo> openSheet(WidgetTester tester) async {
    final repo = await show(
      tester,
      Scaffold(body: Builder(builder: (context) => Center(child: NewCardButton(onTap: () => showFreeCardSheet(context))))),
    );
    await tester.tap(find.byType(NewCardButton));
    await tester.pumpAndSettle();
    return repo;
  }

  test('a sentence with two picked words makes two blank cards', () {
    final words = sentenceWords('میتوکندری انرژی سلول رو به شکل ATP می‌سازه.');
    final cards = blankCards(words, {6, 0});
    expect(cards.length, 2);
    expect(cards[0].where((p) => p.blank).single.text, 'میتوکندری');
    expect(cards[0].first.blank, isTrue);
    expect(cards[1].map((p) => p.text).join(), 'میتوکندری انرژی سلول رو به شکل ATP می‌سازه.');
    expect(cards[1].where((p) => p.blank).single.text, 'ATP');
  });

  test('neighbouring words make one blank; «همه در یک کارت» puts every blank on one card', () {
    final words = sentenceWords('یکای شتاب در SI متر بر مجذور ثانیه است.');
    expect(blankGroups({7, 4, 5, 6}), [(4, 7)]);
    final one = blankCards(words, {4, 5, 6, 7});
    expect(one.length, 1);
    expect(one.single.where((p) => p.blank).single.text, 'متر بر مجذور ثانیه');
    expect(one.single.map((p) => p.text).join(), 'یکای شتاب در SI متر بر مجذور ثانیه است.');

    final two = blankCards(words, {0, 4, 5}, together: true);
    expect(two.length, 1);
    expect(two.single.where((p) => p.blank).map((p) => p.text), ['یکای', 'متر بر']);
    expect(two.single.map((p) => p.text).join(), 'یکای شتاب در SI متر بر مجذور ثانیه است.');
    expect(blankCards(words, {0, 4, 5}).length, 2);
  });

  test('free decks go by their subject', () {
    expect(_box.notes[1].displayTitle, 'فیزیک');
    expect(_box.notes[1].reviewSubject, 'فیزیک');
    expect(const ReviewBoxNote(noteId: freeDeckId, title: '', total: 1, due: 0).displayTitle, 'کارت‌های آزاد');
    expect(_box.notes[0].reviewSubject, isNull);
    const pic = CardDraft.occlusion(image: 'own/x.webp', masks: [ReviewMask(x: 1, y: 2, w: 3, h: 4, target: true)], subject: 'زیست');
    expect(pic.toJson()['kind'], 'occlusion');
    expect((pic.toJson()['masks'] as List).single['target'], isTrue);
  });

  testWidgets('the flashcards tab has «+ کارت» and a deck per subject', (tester) async {
    await show(tester, const AppTabsShell(tabs: [NotesScreen()], titles: null), height: 1000);
    expect(find.byType(NewCardButton), findsOneWidget);
    expect(find.text('فیزیک'), findsWidgets);
    expect(find.text('زیست'), findsWidgets);
    await shoot(tester, 'tab');
  });

  testWidgets('question and answer, several in a row, undo, then done', (tester) async {
    final repo = await openSheet(tester);
    expect(find.text('کارت تازه'), findsOneWidget);
    expect(find.text('سؤال را بنویسید'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'یکای شتاب در SI چیست؟');
    await tester.enterText(find.byType(TextField).at(1), 'متر بر مجذور ثانیه');
    await tester.tap(find.text('فیزیک'));
    await tester.pumpAndSettle();
    await shoot(tester, 'question');

    await tester.tap(find.text('ساختن و بعدی'));
    await tester.pumpAndSettle();
    expect(repo.made.single, {'kind': 'basic', 'front': 'یکای شتاب در SI چیست؟', 'back': 'متر بر مجذور ثانیه', 'subject': 'فیزیک'});
    expect(find.text('۱ کارت ساختید و به جعبه رفت'), findsOneWidget);
    expect(find.text('تمام'), findsOneWidget);
    // The form is empty again; the subject stays.
    expect(find.text('یکای شتاب در SI چیست؟'), findsNothing);

    await tester.enterText(find.byType(TextField).at(0), 'فرمول سرعت متوسط');
    await tester.enterText(find.byType(TextField).at(1), 'جابه‌جایی تقسیم بر زمان');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ساختن و بعدی'));
    await tester.pumpAndSettle();
    expect(repo.made.length, 2);
    expect(repo.made.last['subject'], 'فیزیک');
    expect(find.text('۲ کارت ساختید و به جعبه رفت'), findsOneWidget);
    await shoot(tester, 'row');

    await tester.tap(find.text('برگرداندن'));
    await tester.pumpAndSettle();
    expect(repo.deleted, ['f2']);
    expect(find.text('۱ کارت ساختید و به جعبه رفت'), findsOneWidget);

    await tester.tap(find.text('تمام'));
    await tester.pumpAndSettle();
    expect(find.text('کارت تازه'), findsNothing);
    expect((await SharedPreferences.getInstance()).getStringList(RecentDecks.key), ['فیزیک']);
  });

  testWidgets('the deck field: decks show while typing, look-alikes come first, a new name makes a deck', (tester) async {
    final repo = await openSheet(tester);
    final field = find.descendant(of: find.byType(DeckPicker), matching: find.byType(TextField));
    Future<void> type(String s) async {
      await tester.enterText(field, s);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const ValueKey('deck-field')));
    await tester.pumpAndSettle();
    await type('زی');
    expect(find.descendant(of: find.byType(DeckPicker), matching: find.text('۵ کارت')), findsOneWidget);
    expect(find.text('ساختن دستهٔ «زی»'), findsOneWidget);
    await shoot(tester, 'deck-live');
    await type('فیزیگ');
    expect(find.text('شاید منظورتان این است'), findsOneWidget);
    expect(find.text('نه، دستهٔ «فیزیگ» ساخته شود'), findsOneWidget);
    await shoot(tester, 'deck-similar');
    await type('فیزیک');
    expect(find.byKey(const ValueKey('deck-new')), findsNothing); // it is there already
    await tester.tap(find.bySemanticsLabel('بستن').last);
    await tester.pumpAndSettle();
    expect(find.byType(DeckPicker), findsNothing);

    await tester.tap(find.byKey(const ValueKey('deck-field')));
    await tester.pumpAndSettle();
    await type('عربی');
    await tester.tap(find.byKey(const ValueKey('deck-new')));
    await tester.pumpAndSettle();
    expect(find.text('عربی'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'کتاب');
    await tester.enterText(find.byType(TextField).at(1), 'کتاب‌ها');
    await tester.pumpAndSettle();
    await tester.tap(find.text('به جعبه ببرید'));
    await tester.pumpAndSettle();
    expect(repo.made.single['subject'], 'عربی');
  });

  testWidgets('the card itself suggests its deck', (tester) async {
    await openSheet(tester);
    await tester.enterText(find.byType(TextField).at(0), 'هماتوکریت یعنی چه؟');
    await tester.enterText(find.byType(TextField).at(1), 'نسبت حجم گویچه‌های قرمز به حجم خون');
    await tester.pumpAndSettle();
    expect(find.text('۲ کارت شبیه این داره'), findsOneWidget);
    await shoot(tester, 'deck-suggested');
    await tester.tap(find.text('همین'));
    await tester.pumpAndSettle();
    expect(find.text('۲ کارت شبیه این داره'), findsNothing);
  });

  test('a formula is one word when picking blanks', () {
    expect(sentenceWords(r'سرعت متوسط $v = \frac{d}{t}$ است.'), ['سرعت', 'متوسط', r'$v = \frac{d}{t}$', 'است.']);
  });

  testWidgets('«فرمول» writes a formula into the question; it shows typeset and goes on the card', (tester) async {
    final handle = tester.ensureSemantics();
    final repo = await openSheet(tester);
    await tester.enterText(find.byType(TextField).at(0), 'سرعت متوسط:');
    await tester.enterText(find.byType(TextField).at(1), 'جابه‌جایی تقسیم بر زمان');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('فرمول، روی کارت: سؤال'));
    await tester.pumpAndSettle();
    expect(find.byType(FormulaSheet), findsOneWidget);
    final field = tester.widget<TextField>(find.descendant(of: find.byType(FormulaSheet), matching: find.byType(TextField)));
    field.controller!.value = const TextEditingValue(text: 'v = d / t', selection: TextSelection.collapsed(offset: 9));
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(FormulaSheet), matching: find.byType(ReButton)));
    await tester.pumpAndSettle();
    expect(find.byType(FormulaSheet), findsNothing);
    // Typeset under the field and on the preview card.
    expect(find.byType(MathText), findsNWidgets(2));
    await shoot(tester, 'formula');
    await tester.tap(find.text('به جعبه ببرید'));
    await tester.pumpAndSettle();
    expect((repo.made.single['front'] as String).replaceAll(' ', ''), r'سرعتمتوسط:$v=\frac{d}{t}$');
    handle.dispose();
  });

  testWidgets('blanks: tap words, one card each', (tester) async {
    final repo = await openSheet(tester);
    await tester.tap(find.text('جای خالی'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'میتوکندری انرژی سلول رو به شکل ATP می‌سازه.');
    await tester.pumpAndSettle();
    expect(find.text('روی کلمه‌ای که باید جای خالی شود بزنید'), findsWidgets);
    await tester.tap(find.text('میتوکندری'));
    await tester.tap(find.text('ATP'));
    await tester.tap(find.text('زیست'));
    await tester.pumpAndSettle();
    expect(find.text('۲ کارت را به جعبه ببرید'), findsOneWidget);
    expect(find.text('کارت ۱ از ۲'), findsOneWidget);
    await shoot(tester, 'blank');

    // The preview pages through every card; the arrows don't flip it.
    await tester.tap(find.bySemanticsLabel('کارت بعدی'));
    await tester.pumpAndSettle();
    expect(find.text('کارت ۲ از ۲'), findsOneWidget);
    expect(find.text('پشت'), findsNothing);
    await tester.tap(find.bySemanticsLabel('کارت بعدی')); // last card: stays
    await tester.pumpAndSettle();
    expect(find.text('کارت ۲ از ۲'), findsOneWidget);
    await shoot(tester, 'blank-2');
    await tester.tap(find.bySemanticsLabel('کارت قبلی'));
    await tester.pumpAndSettle();
    expect(find.text('کارت ۱ از ۲'), findsOneWidget);

    // Numbered words, and the switch: one card with both blanks.
    expect(find.text('خاموش: هر جای خالی یک کارت جدا (۲ کارت)'), findsOneWidget);
    expect(find.text('۱'), findsOneWidget);
    expect(find.text('۲'), findsOneWidget);
    await tester.tap(find.text('همه در یک کارت'));
    await tester.pumpAndSettle();
    expect(find.text('به جعبه ببرید'), findsOneWidget);
    expect(find.text('۱'), findsNothing);
    await shoot(tester, 'blank-together');
    await tester.tap(find.text('همه در یک کارت'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('۲ کارت را به جعبه ببرید'));
    await tester.pumpAndSettle();
    expect(repo.made.length, 2);
    expect(repo.made.every((m) => m['kind'] == 'cloze' && m['subject'] == 'زیست'), isTrue);
    expect(find.text('کارت تازه'), findsNothing);
  });

  testWidgets('neighbouring picked words become one blank', (tester) async {
    final repo = await openSheet(tester);
    await tester.tap(find.text('جای خالی'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'یکای شتاب در SI متر بر مجذور ثانیه است.');
    await tester.pumpAndSettle();
    for (final w in ['متر', 'بر', 'مجذور', 'ثانیه']) {
      await tester.tap(find.text(w));
      await tester.pumpAndSettle();
    }
    expect(find.text('کلمه‌های کنار هم با هم یک جای خالی می‌شوند'), findsOneWidget);
    expect(find.text('همه در یک کارت'), findsNothing); // one blank: no switch
    expect(find.text('به جعبه ببرید'), findsOneWidget);
    await shoot(tester, 'blank-joined');
    await tester.tap(find.text('به جعبه ببرید'));
    await tester.pumpAndSettle();
    final parts = (repo.made.single['cloze'] as List).where((p) => p['blank'] == true);
    expect(parts.single['text'], 'متر بر مجذور ثانیه');
  });

  testWidgets('a picture card asks for a picture first', (tester) async {
    await openSheet(tester);
    await tester.tap(find.text('روی عکس'));
    await tester.pumpAndSettle();
    expect(find.text('یک عکس بگذارید'), findsWidgets);
    await shoot(tester, 'picture');
  });
}
