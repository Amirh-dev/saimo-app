import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';
import 'package:simo_learn/presentation/screens/notes/start_cards_screen.dart';

import '../tasks/support/app_fonts.dart';

/// From bought cards to the first review: chapter, new cards a day, today.

const _titles = ['فصل ۱ | غشای یاخته و بافت‌ها', 'فصل ۲ | گوارش و جذب مواد', 'فصل ۳ | تبادل گازها', 'فصل ۴ | گردش مواد در بدن', 'فصل ۵ | تنظیم اسمزی و دفع مواد زائد', 'فصل ۶ | از یاخته تا گیاه', 'فصل ۷ | جذب و انتقال مواد در گیاهان'];
const _counts = [81, 100, 88, 137, 80, 103, 122];

StoreNote _deck(int i, {int inBox = 0, int? cards}) => StoreNote.fromJson({
      'id': 'd$i',
      'code': 'N-$i',
      'kind': 'DECK',
      'title': 'فلش‌کارت زیست دهم | ${_titles[i]}',
      'subject': 'زیست‌شناسی',
      'grade': 10,
      'priceToman': 0,
      'cardCount': cards ?? _counts[i],
      'owned': true,
      'progress': {'cardsInBox': inBox},
    });

class _FakeRepo implements NotesRepository {
  final started = <(String, int)>[];
  List<int> days = [20, 20, 20, 20, 1];
  Object? error;

  @override
  Future<List<int>> startNoteCards(String noteId, int perDay) async {
    if (error != null) throw error!;
    started.add((noteId, perDay));
    return days;
  }

  @override
  Future<List<NoteCardPick>> noteCards(String noteId) async => [
        for (var i = 0; i < 30; i++)
          NoteCardPick(key: 'c$i', sectionKey: 's', sectionTitle: 'گفتار ۱', kind: 'basic', front: 'سؤال', back: 'جواب', inBox: false),
      ];

  @override
  Future<ReviewBox> box() async => ReviewBox.empty;

  @override
  Future<List<ReviewItem>> reviewQueue({String? noteId, int limit = 50, bool hard = false, String? subject}) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => BoxArt.skipRise = true);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async => (await (await boundary.toImage(pixelRatio: 1.5)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    File('$dir/start-$name.png').writeAsBytesSync(bytes!);
  }

  Future<_FakeRepo> show(WidgetTester tester, List<StoreNote> parts, {bool justBought = true, Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeRepo();
    NotesStore.instance.attach(repo);
    await tester.pumpWidget(RepaintBoundary(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StartCardsScreen(parts: parts, justBought: justBought))),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return repo;
  }

  test('choices, chapter names and plan rows', () {
    expect(perDayChoices(81), [10, 20, 30]);
    expect(perDayChoices(20), [10, 20]);
    expect(perDayChoices(7), [10]);
    expect(chapterOf('فصل ۲، گوارش و جذب مواد'), ('۲', 'گوارش و جذب مواد'));
    expect(chapterOf('فرمول‌ها'), (null, 'فرمول‌ها'));
    expect(planRows([20, 20, 20, 20, 1]), [('امروز', 20), ('فردا', 20), ('پس‌فردا', 20), ('۲ روز بعد از آن', 21)]);
    expect(planRows([5, 5, 5, 2]).last, ('سه روز دیگر', 2));
    expect(planRows([5]), [('امروز', 5)]);
  });

  testWidgets('a package: chapter, cards a day, then the first review', (tester) async {
    final repo = await show(tester, [for (var i = 0; i < 7; i++) _deck(i)]);
    expect(find.text('الان کدام فصل را می‌خوانید؟'), findsOneWidget);
    expect(find.text('ادامه با فصل ۱'), findsOneWidget);
    await shoot(tester, '1');
    await tester.tap(find.text('تبادل گازها'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ادامه با فصل ۳'));
    await tester.pumpAndSettle();
    expect(find.text('روز اول حدود ۵ دقیقه، همه در ۵ روز'), findsOneWidget);
    // Back returns to the chapters.
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('غشای یاخته و بافت‌ها'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ادامه با فصل ۱'));
    await tester.pumpAndSettle();
    await shoot(tester, '2');
    expect(repo.started, isEmpty);
    await tester.tap(find.text('شروع با روزی ۲۰ کارت'));
    await tester.pumpAndSettle();
    expect(repo.started, [('d0', 20)]);
    expect(find.text('۲۰ کارت امروز شما آماده است'), findsOneWidget);
    await shoot(tester, '3');
    await tester.tap(find.text('شروع مرور'));
    await tester.pumpAndSettle();
    expect(tester.widget<ReviewScreen>(find.byType(ReviewScreen)).noteId, 'd0');
  });

  testWidgets('the number is kept, and chapters already started come after the waiting ones', (tester) async {
    SharedPreferences.setMockInitialValues({'notes.new_cards_per_day': 10});
    final repo = await show(tester, [_deck(0, inBox: 81), _deck(1, inBox: 30), _deck(2)], justBought: false);
    expect(find.text('۸۱ کارت، در جعبه'), findsOneWidget);
    expect(find.text('۳۰ کارت از ۱۰۰ در جعبه'), findsOneWidget);
    await tester.tap(find.text('ادامه با فصل ۳'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شروع با روزی ۱۰ کارت'));
    await tester.pumpAndSettle();
    expect(repo.started, [('d2', 10)]);
  });

  testWidgets('one deck skips the chapters; nothing new today says so', (tester) async {
    final repo = await show(tester, [_deck(0, inBox: 81)], justBought: false);
    repo.days = [0, 30, 11];
    expect(find.text('هر روز چند کارت تازه؟'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^۳۰ کارت تازه در روز')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شروع با روزی ۳۰ کارت'));
    await tester.pumpAndSettle();
    expect(find.text('کارت‌های تازه از فردا می‌آیند'), findsOneWidget);
    expect(find.text('شروع مرور'), findsNothing);
    await tester.tap(find.text('باشه'));
    await tester.pumpAndSettle();
    expect(find.byType(StartCardsScreen), findsNothing);
  });

  testWidgets('a failure keeps the choice on screen', (tester) async {
    final repo = await show(tester, [_deck(0)]);
    repo.error = Exception('down');
    await tester.tap(find.text('شروع با روزی ۲۰ کارت'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('کارت‌ها اضافه نشد'), findsOneWidget);
    expect(find.text('هر روز چند کارت تازه؟'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('«همه» while picking by hand asks how many a day', (tester) async {
    final repo = await show(tester, [_deck(0), _deck(1)]);
    await tester.tap(find.text('خودم کارت‌ها را یکی‌یکی انتخاب می‌کنم'));
    await tester.pumpAndSettle();
    expect(find.byType(CardPickScreen), findsOneWidget);
    await tester.tap(find.text('همهٔ ۳۰ تا را به جعبه ببرید'));
    await tester.pumpAndSettle();
    expect(find.byType(CardPickScreen), findsNothing);
    expect(find.text('هر روز چند کارت تازه؟'), findsOneWidget);
    expect(repo.started, isEmpty);
  });

  testWidgets('fits a small phone', (tester) async {
    await show(tester, [for (var i = 0; i < 7; i++) _deck(i)], size: const Size(320, 568));
    await tester.tap(find.text('ادامه با فصل ۱'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شروع با روزی ۲۰ کارت'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
