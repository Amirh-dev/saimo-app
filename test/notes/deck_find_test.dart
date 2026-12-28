import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/deck_suggest.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/deck_cards_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_search_screen.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';

import '../tasks/support/app_fonts.dart';

/// Finding and moving cards: deck suggestions, a deck's own page, the search
/// by deck and reviewing just what was found.

ReviewItem _card(String id, String deck, String q, String a, {bool free = true, bool due = false}) => ReviewItem.fromJson({
      'id': id,
      'noteID': free ? freeDeckId : 'n1',
      'noteTitle': free ? '' : deck,
      'source': free ? 'FREE' : 'CARD',
      'subject': free ? deck : 'زیست',
      'front': q,
      'back': a,
      'due': due,
      'intervals': {'again': 60, 'hard': 60, 'good': 86400, 'easy': 86400},
    });

class _Repo implements NotesRepository {
  var cards = [
    _card('1', 'زیست', 'هماتوکریت یعنی چه؟', 'نسبت حجم گویچه‌های قرمز به حجم خون', due: true),
    _card('2', 'زیست', 'گویچه‌های قرمز در فرد بالغ کجا ساخته می‌شوند؟', 'مغز قرمز استخوان'),
    _card('3', 'زیست', 'واحد ساختاری کلیه چیست؟', 'گردیزه (نفرون)'),
    _card('4', 'گردش مواد', 'دریچهٔ بین دهلیز چپ و بطن چپ؟', 'دولختی'),
    _card('5', 'زیست ۱۰ کامل', 'کدام هورمون ساخت گویچه‌های قرمز را زیاد می‌کند؟', 'اریتروپویتین', free: false),
  ];
  final moves = <(List<String>, String)>[];
  final rated = <String>[];

  @override
  Future<List<ReviewItem>> reviewCards({String? noteId}) async => cards;

  @override
  Future<int> moveFreeCards(List<String> ids, String subject) async {
    moves.add((ids, subject));
    cards = [
      for (final c in cards)
        ids.contains(c.id) ? _card(c.id, subject, c.front, c.back, due: c.due) : c
    ];
    return ids.length;
  }

  @override
  Future<int> rate(String id, int rating) async {
    rated.add(id);
    return 2;
  }

  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => [];

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _own = ReviewBoxNote(noteId: freeDeckId, title: '', subject: 'زیست', total: 3, due: 1);
const _box = ReviewBox(dueToday: 1, total: 5, levels: [5, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: [
  _own,
  ReviewBoxNote(noteId: freeDeckId, title: '', subject: 'گردش مواد', total: 1, due: 0),
  ReviewBoxNote(noteId: 'n1', title: 'زیست ۱۰ کامل', subject: 'زیست', total: 1, due: 0),
]);

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    });
    File('$dir/find-$name.png').writeAsBytesSync(bytes!);
  }

  Future<_Repo> show(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repo = _Repo();
    NotesStore.instance.attach(repo);
    NotesStore.instance.set(_box);
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, builder: (_, c) => RepaintBoundary(child: c!), home: page));
    await tester.pumpAndSettle();
    return repo;
  }

  test('decks used last come first; subjects only while there are few decks', () {
    final d = deckChoices(_box.notes, recent: ['گردش مواد', 'تازه'], extra: ['شیمی', 'زیست']);
    expect([for (final x in d) x.name], ['گردش مواد', 'تازه', 'زیست', 'شیمی']);
    expect(deckChoices(_box.notes, extra: ['شیمی'], few: 2).map((x) => x.name), ['زیست', 'گردش مواد']);
  });

  test('live matches and look-alikes', () {
    const decks = [
      DeckChoice(name: 'دستور زبان، گروه اسمی', count: 1),
      DeckChoice(name: 'گردش مواد در بدن', count: 2),
      DeckChoice(name: 'لغت‌های زبان', count: 3),
    ];
    List<String> names(List<DeckChoice> d) => [for (final x in d) x.name];
    expect(names(matchDecks('گر', decks)), ['گردش مواد در بدن', 'دستور زبان، گروه اسمی']);
    expect(names(matchDecks('لغت های', decks)), ['لغت‌های زبان']);
    expect(matchDecks('گردش خون', decks), isEmpty);
    expect(names(similarDecks('گردش خون', decks)), ['گردش مواد در بدن']);
    expect(similarDecks('عربی', decks), isEmpty);
  });

  test('a card nobody has seen the like of suggests nothing', () {
    final g = DeckGuess(_Repo().cards);
    expect(g.of('گویچه قرمز چه شکلی دارد؟')?.deck, 'زیست');
    expect(g.of('پایتخت فرانسه کجاست؟'), isNull);
    expect(g.of(''), isNull);
  });

  testWidgets('a deck\'s cards: search, long press, move together, undo', (tester) async {
    final repo = await show(tester, const DeckCardsScreen(deck: _own));
    expect(find.text('۳ کارت'), findsOneWidget);
    await shoot(tester, 'deck');
    await tester.longPress(find.text('هماتوکریت یعنی چه؟'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('در فرد بالغ'));
    await tester.pumpAndSettle();
    expect(find.text('۲ کارت انتخاب شد'), findsOneWidget);
    await shoot(tester, 'picked');
    await tester.tap(find.text('بردن به دستهٔ دیگر'));
    await tester.pumpAndSettle();
    expect(find.text('به کدام دسته بروند؟'), findsOneWidget);
    await shoot(tester, 'move');
    await tester.tap(find.text('گردش مواد'));
    await tester.pumpAndSettle();
    expect(repo.moves.single.$1.toSet(), {'1', '2'});
    expect(repo.moves.single.$2, 'گردش مواد');
    expect(find.text('۱ کارت'), findsOneWidget);
    await shoot(tester, 'moved');
    await tester.tap(find.text('برگرداندن'));
    await tester.pumpAndSettle();
    expect(repo.moves.last.$2, 'زیست');
    expect(find.text('۳ کارت'), findsOneWidget);
  });

  testWidgets('a bought deck can only be looked at', (tester) async {
    await show(tester, DeckCardsScreen(deck: _box.notes.last));
    await tester.longPress(find.textContaining('کدام هورمون'));
    await tester.pumpAndSettle();
    expect(find.textContaining('انتخاب شد'), findsNothing);
  });

  testWidgets('names come on top, and a deck opens from its name', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    NotesStore.instance.attach(_Repo());
    NotesStore.instance.set(_box);
    await tester.pumpWidget(MaterialApp(builder: (_, child) => RepaintBoundary(child: child!), home: const NotesSearchScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'گردش');
    await tester.pumpAndSettle();
    expect(find.text('اسم‌ها'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'زیست');
    await tester.pumpAndSettle();
    expect(find.text('اسم‌ها'), findsOneWidget);
    expect(find.text('دستهٔ فلش‌کارت، ۳ کارت'), findsOneWidget);
    await shoot(tester, 'names');
    await tester.tap(find.text('دستهٔ فلش‌کارت، ۳ کارت'));
    await tester.pumpAndSettle();
    expect(find.byType(DeckCardsScreen), findsOneWidget);
  });

  testWidgets('search by deck, then review just those: only due cards are graded', (tester) async {
    final repo = await show(tester, const NotesSearchScreen());
    await tester.enterText(find.byType(TextField), 'گویچه قرمز');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('همه ۳'), findsOneWidget);
    expect(find.text('کارت‌های خودم ۲'), findsOneWidget);
    expect(find.text('خریدهای من ۱'), findsOneWidget);
    expect(find.text('زیست ۱۰ کامل'), findsOneWidget);
    await shoot(tester, 'search');
    await tester.tap(find.text('کارت‌های خودم ۲'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مرور همین ۲ کارت'));
    await tester.pumpAndSettle();
    expect(find.byType(ReviewScreen), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byType(ReviewScreen));
      await tester.pumpAndSettle();
      if (i == 1) {
        expect(find.text('فقط تمرین'), findsOneWidget);
        await shoot(tester, 'practice');
      }
      await tester.tap(find.text('یادم بود'));
      await tester.pumpAndSettle();
    }
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('این کارت‌ها تمام شد'), findsOneWidget);
    expect(repo.rated, ['1']);
    await shoot(tester, 'done');
  });
}
