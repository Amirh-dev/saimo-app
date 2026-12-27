import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/notes/store_screen.dart';

import '../tasks/support/app_fonts.dart';

/// Card decks: the general store with its kind tabs, a deck's page before
/// and after buying, and bought decks in the backpack's flashcards tab.

Map<String, dynamic> _item(String id, String kind, String title, {int price = 49000, int cards = 0, int questions = 0, bool owned = false, int? inBox}) => {
      'id': id,
      'code': 'N-$id',
      'kind': kind,
      'title': title,
      'subject': 'فیزیک',
      'grade': 12,
      'priceToman': price,
      'sectionCount': kind == 'NOTE' ? 6 : 0,
      'questionCount': questions,
      'cardCount': cards,
      'owned': owned,
      'author': {'id': 'a', 'displayName': 'خانم رضایی'},
      if (inBox != null) 'progress': {'cardsInBox': inBox},
      if (kind == 'PACKAGE') 'package': {'notes': 1, 'exams': 4, 'decks': 1, 'sections': 8, 'questions': 95, 'cards': 160, 'separateToman': 415000},
    };

StoreNote _n(Map<String, dynamic> j) => StoreNote.fromJson(j);

const _fronts = ['یکای شتاب در SI', 'معادلهٔ مستقل از زمان', 'شیب نمودار سرعت-زمان', 'سقوط آزاد: شتاب = ……', 'جابه‌جایی در حرکت یکنواخت', 'تندی متوسط چیست؟'];

NoteDetail _deck({bool owned = false}) => NoteDetail.fromJson({
      'note': _item('d1', 'DECK', '۱۲۰ کارت فرمول حرکت', cards: 120, owned: owned, inBox: owned ? 30 : null)..['subtitle'] = 'همهٔ فرمول‌ها و یکاهای فصل ۱، برای مرور هر روز.',
      'sections': [],
      'cardPreview': [
        for (var i = 0; i < _fronts.length; i++)
          {'key': 'c$i', 'sectionKey': i < 3 ? 'حرکت با شتاب ثابت' : 'سقوط آزاد', 'sectionTitle': i < 3 ? 'حرکت با شتاب ثابت' : 'سقوط آزاد', 'kind': 'basic', 'front': _fronts[i], 'back': owned ? 'جواب' : ''},
      ],
      'packages': owned ? [] : [_item('p1', 'PACKAGE', 'بستهٔ فصل ۱ فیزیک دوازدهم', price: 290000)],
    });

class _FakeRepo implements NotesRepository {
  final kinds = <String>[];
  List<NoteTag> asked = const [];
  bool tagsKnown = true;

  @override
  Future<List<NoteTag>> storeTags({String? subject}) async => !tagsKnown
      ? const []
      : [
          const NoteTag(NoteTagKind.grade, 'یازدهم'),
          const NoteTag(NoteTagKind.grade, 'دوازدهم'),
          const NoteTag(NoteTagKind.major, 'ریاضی'),
          const NoteTag(NoteTagKind.major, 'تجربی'),
          const NoteTag(NoteTagKind.subject, 'فیزیک'),
          const NoteTag(NoteTagKind.chapter, 'فصل ۱ - حرکت بر خط راست'),
          const NoteTag(NoteTagKind.chapter, 'فصل ۲ - دینامیک'),
          const NoteTag(NoteTagKind.type, 'جامع'),
          const NoteTag(NoteTagKind.type, 'تمرین تیپ'),
        ];

  @override
  Future<List<StoreNote>> store({String? subject, String? search, bool exams = false, List<NoteTag> tags = const []}) async {
    kinds.add(exams ? 'EXAM' : 'NOTE');
    asked = tags;
    return exams
        ? [for (var i = 1; i <= 5; i++) _n(_item('e$i', 'EXAM', 'آزمون مبحثی $i', questions: 20, price: 15000))]
        : [_n(_item('n1', 'NOTE', 'حرکت بر خط راست', cards: 40, price: 190000)), _n(_item('n2', 'NOTE', 'دینامیک', cards: 30, price: 0))];
  }

  @override
  Future<List<StoreNote>> packages({String? subject, String? search, List<NoteTag> tags = const []}) async {
    kinds.add('PACKAGE');
    return [_n(_item('p1', 'PACKAGE', 'بستهٔ فصل ۱ فیزیک دوازدهم', price: 290000))];
  }

  @override
  Future<List<StoreNote>> decks({String? subject, String? search, List<NoteTag> tags = const []}) async {
    kinds.add('DECK');
    return [
      _n(_item('d1', 'DECK', '۱۲۰ کارت فرمول حرکت', cards: 120)),
      _n(_item('d2', 'DECK', 'یکاها و تبدیل‌ها', cards: 60, price: 0)),
    ];
  }

  @override
  Future<List<String>> subjects() async => ['فیزیک', 'زیست', 'شیمی'];

  @override
  Future<NoteDetail> detail(String id) async => _deck(owned: owned);
  bool owned = false;

  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => [];

  @override
  Future<List<StoreNote>> myDecks() async => [_n(_item('d1', 'DECK', '۱۲۰ کارت فرمول حرکت', cards: 120, owned: true, inBox: 30))];

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => BoxArt.skipRise = true);

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/deck-$name.png').writeAsBytesSync(bytes!);
  }

  Future<_FakeRepo> show(WidgetTester tester, Widget screen, {double height = 844, _FakeRepo? repo}) async {
    tester.view.physicalSize = Size(390 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final r = repo ?? _FakeRepo();
    NotesStore.instance.attach(r);
    await tester.pumpWidget(RepaintBoundary(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: screen)),
    ));
    await tester.pumpAndSettle();
    return r;
  }

  test('a deck reads as a deck, with its preview', () {
    final d = _deck();
    expect(d.note.isDeck, isTrue);
    expect(d.note.isExam || d.note.isPackage, isFalse);
    expect(d.cardPreview.length, 6);
    expect(d.cardPreview.first.back, '');
    expect(_n(_item('p', 'PACKAGE', 'x')).package!.decks, 1);
  });

  testWidgets('the store shows every kind under «همه» and one kind per tab', (tester) async {
    final repo = await show(tester, const StoreScreen(), height: 1900);
    expect(find.text('فروشگاه'), findsOneWidget);
    expect(repo.kinds.toSet(), {'NOTE', 'EXAM', 'PACKAGE', 'DECK'});
    for (final t in ['بسته‌ها', 'جزوه‌ها', 'آزمون‌ها', 'فلش‌کارت‌ها']) {
      expect(find.text(t), findsNWidgets(2), reason: t); // the tab and the section
    }
    // Five exam sets: four here and a way into the tab.
    expect(find.text('آزمون مبحثی ۵'), findsNothing);
    expect(find.text('آزمون مبحثی ۴'), findsWidgets);
    expect(find.text('همه رو ببین'), findsOneWidget);
    // The bought deck is only in its closed row.
    expect(find.text('خریدهای من'), findsOneWidget);
    expect(find.text('۱۲۰ کارت فرمول حرکت'), findsNothing);
    await shoot(tester, 'store-all');

    repo.kinds.clear();
    await tester.tap(find.text('همه رو ببین'));
    await tester.pumpAndSettle();
    expect(repo.kinds, ['EXAM']);
    expect(find.text('آزمون مبحثی ۵'), findsWidgets);

    repo.kinds.clear();
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    expect(repo.kinds, ['DECK']);
    expect(find.text('یکاها و تبدیل‌ها'), findsWidgets);
    expect(find.text('حرکت بر خط راست'), findsNothing);
    await shoot(tester, 'store-decks');
    expect(tester.getSize(find.byKey(const ValueKey('bought-decks'))).height, 44);
    await tester.tap(find.byKey(const ValueKey('bought-decks')));
    await tester.pumpAndSettle();
    expect(find.text('۱۲۰ کارت فرمول حرکت'), findsWidgets);
    await shoot(tester, 'store-bought');
    await tester.tap(find.byKey(const ValueKey('bought-decks')));
    await tester.pumpAndSettle();
    expect(find.text('۱۲۰ کارت فرمول حرکت'), findsNothing);
  });

  testWidgets('a deck before buying: fronts only, its package, the buy bar', (tester) async {
    await show(tester, const NoteDetailScreen(noteId: 'd1'), height: 1200);
    expect(find.text('نمونهٔ کارت‌ها'), findsOneWidget);
    expect(find.text(_fronts[0]), findsOneWidget);
    expect(find.text('خرید فلش‌کارت‌ها'), findsOneWidget);
    expect(find.textContaining('بستهٔ فصل ۱ فیزیک دوازدهم'), findsOneWidget);
    await shoot(tester, 'page');
  });

  testWidgets('a bought deck: cards still to pick, no buy bar', (tester) async {
    final repo = _FakeRepo()..owned = true;
    await show(tester, const NoteDetailScreen(noteId: 'd1'), repo: repo);
    expect(find.text('۹۰ کارت این دسته هنوز تو جعبه نیست'), findsOneWidget);
    expect(find.text('خرید فلش‌کارت‌ها'), findsNothing);
    expect(find.text('۳۰ تا تو جعبه'), findsOneWidget);
    await shoot(tester, 'owned');
  });

  testWidgets('bought decks sit in the backpack flashcards tab', (tester) async {
    NotesStore.instance.set(ReviewBox.empty);
    await show(tester, const AppTabsShell(tabs: [NotesScreen()], titles: null), height: 1000);
    await tester.tap(find.text('فلش‌کارت‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('۱۲۰ کارت فرمول حرکت'), findsOneWidget);
    // The store is a row at the foot of this tab, not the banner.
    expect(find.text('همه‌چی آماده‌ست'), findsNothing);
    expect(find.text('فلش‌کارت‌های آماده'), findsOneWidget);
    await shoot(tester, 'backpack');
  });

  testWidgets('the store filters by tags; chapters wait for a subject', (tester) async {
    final repo = await show(tester, const StoreScreen());
    await shoot(tester, 'filter-0');
    await tester.tap(find.text('فیلتر'));
    await tester.pumpAndSettle();
    expect(find.text('درس'), findsNothing);
    expect(find.text('فصل ۲ - دینامیک'), findsNothing);
    expect(find.textContaining('اول از بالای فروشگاه'), findsOneWidget);
    await shoot(tester, 'filter-1');
    await tester.tap(find.text('دوازدهم'));
    await tester.tap(find.text('ببینم چی هست'));
    await tester.pumpAndSettle();
    expect(repo.asked, [const NoteTag(NoteTagKind.grade, 'دوازدهم')]);

    // With a subject its chapters can be picked; leaving the subject drops them.
    await tester.tap(find.text('فیزیک').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('فیلتر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('فصل ۲ - دینامیک'));
    await tester.pumpAndSettle();
    await shoot(tester, 'filter-2');
    await tester.tap(find.text('ببینم چی هست'));
    await tester.pumpAndSettle();
    expect(repo.asked.length, 2);
    await shoot(tester, 'filter-3');
    await tester.drag(find.text('فیلتر'), const Offset(700, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('همهٔ درس‌ها'), warnIfMissed: false);
    await tester.pumpAndSettle();
    if (repo.asked.length == 2) {
      await tester.drag(find.text('همهٔ درس‌ها'), const Offset(200, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('همهٔ درس‌ها'));
      await tester.pumpAndSettle();
    }
    expect(repo.asked, [const NoteTag(NoteTagKind.grade, 'دوازدهم')]);
    await tester.drag(find.text('همهٔ درس‌ها'), const Offset(-700, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('دوازدهم'));
    await tester.pumpAndSettle();
    expect(repo.asked, isEmpty);
  });

  testWidgets('a server without tags: no filter', (tester) async {
    await show(tester, const StoreScreen(), repo: _FakeRepo()..tagsKnown = false);
    expect(find.text('فیلتر'), findsNothing);
    expect(find.text('همهٔ درس‌ها'), findsOneWidget);
  });
}
