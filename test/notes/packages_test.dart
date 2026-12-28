import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/presentation/screens/notes/sample_screens.dart';
import 'package:simo_learn/utils/_utils.dart';

import '../tasks/support/app_fonts.dart';

/// Packages: the models, the package page, the card pick after buying and the
/// gallery.

const _sections = ['شناخت حرکت', 'سرعت و تندی متوسط', 'سرعت لحظه‌ای'];
const _fronts = [
  'جابه‌جایی با مسافت پیموده‌شده چه تفاوتی دارد؟',
  'مبدأ مکان را چطور انتخاب می‌کنیم؟',
  'بردار مکان در لحظهٔ t',
  'تندی متوسط = …… تقسیم بر زمان',
  'سرعت متوسط کی صفر می‌شود؟',
  'یکای سرعت در SI',
  'شیب خط مماس بر نمودار مکان-زمان',
];

class _FakeRepo implements NotesRepository {
  final cards = <NoteCardPick>[
    for (var i = 0; i < _fronts.length; i++)
      NoteCardPick(
        key: 'c$i',
        sectionKey: 's${i ~/ 3}',
        sectionTitle: _sections[i ~/ 3],
        kind: 'basic',
        front: _fronts[i],
        back: 'جواب کارت ${i + 1}',
        inBox: i == 1,
      ),
  ];
  final allCalls = <String>[];
  final toggles = <String>[];

  @override
  Future<List<NoteCardPick>> noteCards(String noteId) async => cards;

  @override
  Future<int> setCardsInBox(String noteId, {List<String> keys = const [], bool all = false}) async {
    allCalls.add(noteId);
    return cards.length;
  }

  @override
  Future<void> setInBox(String noteId, ReviewSource source, String key, bool inBox) async => toggles.add('$key:$inBox');

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

StoreNote _note(String id, String title, {bool exam = false, int cards = 0, int questions = 0, int price = 0, bool owned = false, bool only = false}) =>
    StoreNote.fromJson({
      'id': id,
      'code': 'N-$id',
      'kind': exam ? 'EXAM' : 'NOTE',
      'title': title,
      'subject': 'فیزیک',
      'grade': 12,
      'priceToman': price,
      'sectionCount': exam ? 0 : 8,
      'questionCount': questions,
      'cardCount': cards,
      'owned': owned,
      'comesWithNote': only,
    });

NoteDetail _package({bool owned = false}) => NoteDetail.fromJson({
      'note': {
        'id': 'p1',
        'code': 'N-2041',
        'kind': 'PACKAGE',
        'title': 'بستهٔ فصل ۱ فیزیک دوازدهم',
        'subtitle': 'بخون، تست بزن، با کارت مرور کن.',
        'subject': 'فیزیک',
        'grade': 12,
        'coverURL': 'preset:dots',
        'priceToman': 290000,
        'owned': owned,
        'author': {'id': 'a', 'displayName': 'خانم رضایی'},
        'package': {'notes': 1, 'exams': 4, 'sections': 8, 'questions': 95, 'cards': 7, 'separateToman': 415000},
      },
      'sections': [],
      'samples': [
        {'noteID': 'n1', 'kind': 'NOTE', 'title': 'جزوهٔ حرکت بر خط راست', 'sectionKey': 's1', 'sectionTitle': 'شناخت حرکت', 'questions': [], 'cards': [], 'total': 8},
        {
          'noteID': 'e1',
          'kind': 'EXAM',
          'title': 'آزمون جامع فصل ۱',
          'questions': [
            {
              'key': 'q1',
              'type': 'choice',
              'text': 'متحرکی در ۵ ثانیه ۳۰ متر در جهت مثبت محور جابه‌جا می‌شود. سرعت متوسط آن چقدر است؟',
              'options': [
                for (final o in ['۳', '۶', '۱۵', '۱۵۰']) {'text': '$o متر بر ثانیه'},
              ],
              'source': {'label': 'کنکور ۱۴۰۲'},
              'difficulty': 'EASY',
            },
            {'key': 'q2', 'type': 'typed', 'text': 'جابه‌جایی یک دور کامل دور میدان چند متر است؟', 'options': []},
          ],
          'cards': [],
          'total': 40,
        },
        {
          'noteID': 'd1',
          'kind': 'DECK',
          'title': 'کارت‌های فرمول',
          'questions': [],
          'cards': [
            for (var i = 0; i < 3; i++) {'key': 'c$i', 'kind': 'basic', 'front': _fronts[i], 'back': ''},
          ],
          'total': 60,
        },
      ],
      'items': [
        _json(_note('n1', 'جزوهٔ حرکت بر خط راست', cards: 7, price: 190000, owned: owned)),
        _json(_note('e1', 'آزمون جامع فصل ۱', exam: true, questions: 40, owned: owned, only: true)),
        _json(_note('e2', 'مبحثی: سرعت متوسط', exam: true, questions: 15, owned: owned)),
        _json(_note('e3', 'مبحثی: نمودار مکان-زمان', exam: true, questions: 20, price: 15000, owned: owned)),
        _json(_note('e4', 'مبحثی: سرعت لحظه‌ای', exam: true, questions: 20, owned: owned, only: true)),
      ],
    });

Map<String, dynamic> _json(StoreNote n) => {
      'id': n.id,
      'code': n.code,
      'kind': n.isExam ? 'EXAM' : 'NOTE',
      'title': n.title,
      'subject': n.subject,
      'grade': n.grade,
      'priceToman': n.priceToman,
      'sectionCount': n.sectionCount,
      'questionCount': n.questionCount,
      'cardCount': n.cardCount,
      'owned': n.owned,
      'comesWithNote': n.comesWithNote,
    };

void main() {
  late HttpServer server;
  setUpAll(() async {
    await loadAppFonts();
    // Widget tests block the network; the picture comes from a local server.
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) {
      r.response.headers.contentType = ContentType('image', 'svg+xml', charset: 'utf-8');
      r.response.write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 260"><rect width="400" height="260" fill="#fbeee0"/>'
          '<circle cx="200" cy="130" r="80" fill="#e58a8a"/><rect x="20" y="30" width="90" height="26" fill="#333"/><rect x="290" y="200" width="90" height="26" fill="#333"/></svg>');
      r.response.close();
    });
  });
  tearDownAll(() => server.close(force: true));

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/pkg-$name.png').writeAsBytesSync(bytes!);
  }

  Future<_FakeRepo> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repo = _FakeRepo();
    NotesStore.instance.attach(repo);
    await tester.pumpWidget(RepaintBoundary(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: screen)),
    ));
    await tester.pumpAndSettle();
    return repo;
  }

  test('models read packages, totals and the pointer into a note', () {
    final d = _package();
    expect(d.note.isPackage, isTrue);
    expect(d.note.package!.separateToman, 415000);
    expect(d.items.length, 5);
    expect(packageChips(d.note.package!), ['۱ جزوه، ۸ بخش', '۴ آزمون', '۹۵ سؤال', '۷ فلش‌کارت']);
    final q = NoteQuestion.fromJson({
      'key': 'q1',
      'type': 'choice',
      'text': 'سؤال',
      'seeInNote': {'noteID': 'n1', 'noteTitle': 'حرکت', 'sectionKey': 's2', 'sectionTitle': 'سرعت متوسط'},
    });
    expect(q.seeInNote!.sectionKey, 's2');
    expect(NoteQuestion.fromJson({'key': 'q2', 'text': ''}).seeInNote, isNull);
    // An old server's note: no package, no lists.
    final old = NoteDetail.fromJson({'note': _json(_note('n1', 'x')), 'sections': []});
    expect(old.note.isPackage, isFalse);
    expect(old.packages, isEmpty);
  });

  testWidgets('the package page lists its parts and the price beside the parts', (tester) async {
    final d = _package();
    final opened = <NoteSample>[];
    await show(
      tester,
      NotesPage(
        bottom: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: PackageBuyBar(note: d.note, buying: false, onBuy: () {})),
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 30), children: [PackageBody(detail: d, onOpen: (_) {}, onSample: opened.add)]),
      ),
    );
    expect(find.text('در این بسته'), findsOneWidget);
    expect(find.text('۴ آزمون'), findsWidgets);
    expect(find.textContaining('جدا جدا'), findsOneWidget);
    expect(find.text('۱ آزمون دیگر را ببینید'), findsOneWidget);
    // Something to look at before buying.
    expect(find.text('پیش از خرید ببینید'), findsOneWidget);
    await shoot(tester, 'page');
    await tester.tap(find.text('شناخت حرکت'));
    expect(opened.single.sectionKey, 's1');
    await tester.tap(find.text('۲ سؤال نمونه'));
    await tester.pumpAndSettle();
    expect(find.text('سؤال‌های نمونه'), findsOneWidget);
    expect(find.text('۶ متر بر ثانیه'), findsOneWidget);
    await shoot(tester, 'samples');
    await tester.tap(find.bySemanticsLabel('برگشت'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('۱ آزمون دیگر را ببینید'));
    await tester.pumpAndSettle();
    await shoot(tester, 'page-2');
    await tester.tap(find.text('۱ آزمون دیگر را ببینید'));
    await tester.pumpAndSettle();
    expect(find.text('مبحثی: سرعت لحظه‌ای'), findsOneWidget);
  });

  testWidgets('whole sample cards of every deck: pick a deck, turn a card over, go on to the next deck', (tester) async {
    Map<String, dynamic> deck(int n, String name) => {
          'noteID': 'd$n',
          'kind': 'DECK',
          'title': 'زیست دهم | فصل ${faNum(n)} | $name',
          'cards': [
            {'key': 'a', 'kind': 'cloze', 'sectionTitle': 'بخش $name', 'front': 'سؤال $name ……', 'back': 'جواب $name'},
            {
              'key': 'b',
              'kind': 'occlusion',
              'sectionTitle': 'شکل $name',
              'front': 'کارت تصویری',
              'back': 'آئورت',
              'frontImageURL': 'http://127.0.0.1:${server.port}/sample.svg',
              'masks': [{'x': 5, 'y': 11.5, 'w': 22.5, 'h': 10, 'target': true, 'label': 'آئورت'}],
            },
          ],
          'total': 80,
        };
    final d = NoteDetail.fromJson({
      'note': _json(_note('p1', 'زیست')),
      'sections': [],
      'samples': [{'noteID': 'd1', 'kind': 'DECK', 'title': 'قدیمی', 'cards': [{'key': 'a', 'kind': 'basic', 'front': 'فقط رو', 'back': ''}], 'total': 80}],
      'cardSamples': [deck(1, 'غشا'), deck(2, 'گوارش')],
    });
    expect(sampleNames(d.cardSamples), ['فصل ۱، غشا', 'فصل ۲، گوارش']);
    await show(tester, NotesPage(child: ListView(children: [SamplesBlock(samples: d.samples, cardSamples: d.cardSamples, onSection: (_) {})])));
    // The whole cards replace the older fronts-only ones.
    expect(find.text('فقط رو'), findsNothing);
    expect(find.text('سؤال غشا ……'), findsOneWidget);
    await tester.tap(find.text('فصل ۲، گوارش'));
    await tester.pumpAndSettle();
    expect(find.text('سؤال غشا ……'), findsNothing);
    await tester.tap(find.text('سؤال گوارش ……'));
    await tester.pumpAndSettle();
    expect(find.text('۳ از ۴'), findsOneWidget);
    // Nothing to put into a box yet.
    expect(find.text('به جعبه ببرید'), findsNothing);
    await tester.tap(find.text('دیدن جواب'));
    await tester.pumpAndSettle();
    expect(find.text('جواب گوارش'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('کارت بعدی'));
    await tester.pumpAndSettle();
    expect(find.text('نام جاهای پوشیده چیست؟'), findsOneWidget);
  });

  testWidgets('after buying: one button puts every card in the box', (tester) async {
    final repo = await show(tester, CardPickScreen(parts: _package(owned: true).items, justBought: true));
    expect(find.text('بسته مال شما شد'), findsOneWidget);
    expect(find.text('۱ از ۷'), findsOneWidget);
    expect(find.text('سرعت لحظه‌ای'), findsOneWidget);
    await shoot(tester, 'pick');
    await tester.tap(find.text('۶ کارت باقی‌مانده را هم ببرید'));
    await tester.pumpAndSettle();
    expect(repo.allCalls, ['n1']);
  });

  testWidgets('a picture card shows its picture, covered then open with the names', (tester) async {
    final card = NoteCardPick.fromJson({
      'key': 'fig',
      'sectionKey': 's0',
      'sectionTitle': 'قلب',
      'kind': 'occlusion',
      'front': 'کارت تصویری',
      'back': 'بطن چپ، آئورت',
      'inBox': false,
      'frontImageURL': 'http://127.0.0.1:${server.port}/heart.svg',
      'masks': [
        {'x': 5, 'y': 11.5, 'w': 22.5, 'h': 10, 'target': true, 'label': 'بطن چپ'},
        {'x': 72.5, 'y': 77, 'w': 22.5, 'h': 10, 'target': true, 'label': 'آئورت'},
      ],
    });
    // Toggling the box keeps the picture.
    expect(card.withInBox(true).masks.length, 2);
    expect(card.withInBox(true).isPicture, isTrue);
    final repo = await show(tester, const SizedBox());
    repo.cards.insert(0, card);
    await tester.pumpWidget(RepaintBoundary(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: CardPickScreen(key: UniqueKey(), parts: _package(owned: true).items))),
    ));
    Future<void> load() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    await tester.pumpAndSettle();
    await load();
    expect(find.text('کارت تصویری'), findsNothing);
    Finder places(Color? fill) => find.descendant(
        of: find.byType(PickPicture),
        matching: find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color == fill));
    expect(places(AppColors.primary), findsNWidgets(2));
    // The covers lie on the picture itself, also in the small card.
    final small = tester.getSize(find.byType(PickPicture));
    expect(small.width / small.height, closeTo(400 / 260, 0.02));
    await shoot(tester, 'picture-pick');
    await tester.tap(find.byType(CardThumb).first);
    await tester.pumpAndSettle();
    await load();
    expect(find.text('نام جاهای پوشیده چیست؟'), findsOneWidget);
    await shoot(tester, 'picture-front');
    await tester.tap(find.text('نام جاهای پوشیده چیست؟'));
    await tester.pumpAndSettle();
    expect(find.text('بطن چپ، آئورت'), findsOneWidget);
    expect(find.text('—'), findsNothing);
    expect(places(AppColors.primary), findsNothing);
    expect(places(null), findsNWidgets(2));
    await shoot(tester, 'picture-back');
  });

  testWidgets('the gallery flips, moves and toggles one card', (tester) async {
    final repo = await show(tester, CardPickScreen(parts: _package(owned: true).items));
    await tester.tap(find.text(_fronts[3]));
    await tester.pumpAndSettle();
    expect(find.text('۴ از ۷'), findsOneWidget);
    expect(find.text('۱ تا در جعبه'), findsOneWidget);
    await shoot(tester, 'gallery');

    await tester.tap(find.text('به جعبه ببرید'));
    await tester.pumpAndSettle();
    expect(repo.toggles, ['c3:true']);
    expect(find.text('۲ تا در جعبه'), findsOneWidget);

    await tester.tap(find.text(_fronts[3]));
    await tester.pumpAndSettle();
    expect(find.text('جواب کارت 4'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('کارت بعدی'));
    await tester.pumpAndSettle();
    expect(find.text('۵ از ۷'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('بستن'));
    await tester.pumpAndSettle();
    expect(find.text('۲ از ۷'), findsOneWidget);
  });

  testWidgets('a package of decks says how it helps, shows a card and lists its chapters', (tester) async {
    const parts = [('غشای یاخته و بافت‌ها', 81), ('گوارش و جذب مواد', 100), ('تبادل گازها', 88), ('گردش مواد در بدن', 137), ('تنظیم اسمزی و دفع مواد زائد', 80), ('از یاخته تا گیاه', 103), ('جذب و انتقال مواد در گیاهان', 122)];
    NoteDetail bio({bool owned = false}) => NoteDetail.fromJson({
          'note': {
            ..._json(_note('p1', 'فلش‌کارت زیست دهم')),
            'kind': 'PACKAGE',
            'subject': 'زیست‌شناسی',
            'priceToman': 290000,
            'owned': owned,
            'package': {'notes': 0, 'exams': 0, 'decks': 7, 'sections': 0, 'questions': 0, 'cards': 711, 'separateToman': 0},
          },
          'sections': [],
          'items': [
            for (final (i, (name, cards)) in parts.indexed)
              {'id': 'd$i', 'kind': 'DECK', 'title': 'فلش‌کارت زیست دهم | فصل ${i + 1} | $name', 'subject': 'زیست‌شناسی', 'cardCount': cards, 'owned': owned, 'progress': {'cardsInBox': 0}},
          ],
          'cardSamples': [
            for (final (i, (name, cards)) in parts.indexed)
              {
                'noteID': 'd$i',
                'kind': 'DECK',
                'title': 'فلش‌کارت زیست دهم | فصل ${i + 1} | $name',
                'cards': [{'key': 'a', 'kind': 'basic', 'sectionTitle': 'گفتار ۱', 'front': i == 0 ? 'کدام اندامک انرژی یاخته را تأمین می‌کند؟' : 'سؤال $name', 'back': i == 0 ? 'راکیزه' : 'جواب'}],
                'total': cards,
              },
          ],
        });
    Future<_FakeRepo> page(NoteDetail d) async {
      final repo = await show(
        tester,
        NotesPage(
          bottom: d.note.owned ? null : Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: PackageBuyBar(note: d.note, buying: false, onBuy: () {})),
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 30), children: [PackageBody(detail: d, onOpen: (_) {}, onSample: (_) {}, onCards: () {})]),
        ),
      );
      tester.view.physicalSize = Size(tester.view.physicalSize.width, 1190 * tester.view.devicePixelRatio);
      await tester.pumpAndSettle();
      return repo;
    }

    final d = bio();
    expect(isCardPackage(d.note), isTrue);
    await page(d);
    expect(find.text('۷ فصل'), findsOneWidget);
    expect(find.text('۷۱۱ کارت'), findsOneWidget);
    expect(find.text('چطور کمک می‌کند؟'), findsOneWidget);
    expect(find.text('راکیزه'), findsOneWidget);
    expect(find.text('فصل‌های این بسته'), findsOneWidget);
    expect(find.text('۱۳۷ کارت'), findsOneWidget);
    expect(find.text('یک بار، برای همیشه'), findsOneWidget);
    await shoot(tester, 'cards-page');
    await tester.tap(find.text('دیدن نمونه‌های هر ۷ فصل'));
    await tester.pumpAndSettle();
    expect(find.text('فصل ۲، گوارش و جذب مواد'), findsOneWidget);
    await shoot(tester, 'cards-samples');
    // Owned: no selling, the way to the box instead.
    await tester.pumpWidget(const SizedBox());
    await page(bio(owned: true));
    expect(find.text('چطور کمک می‌کند؟'), findsNothing);
    expect(find.text('پیش از خرید امتحان کنید'), findsNothing);
    expect(find.text('اضافه کردن کارت‌ها به جعبه'), findsOneWidget);
  });
}
