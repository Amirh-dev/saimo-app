import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/presentation/screens/notes/store_screen.dart';

import '../tasks/support/app_fonts.dart';

/// The price before a discount, crossed out next to what the student pays.

StoreNote _bio({int price = 190000, int list = 295000, bool owned = false, String kind = 'PACKAGE', bool only = false}) => StoreNote.fromJson({
      'id': 'p$price$list$kind',
      'code': 'N-1',
      'kind': kind,
      'title': 'فلش‌کارت زیست دهم | بستهٔ کامل',
      'subject': 'زیست‌شناسی',
      'grade': 10,
      'priceToman': price,
      'listPriceToman': list,
      'cardCount': 711,
      'owned': owned,
      'comesWithNote': only,
      'author': {'id': 'a', 'displayName': 'تیم سایمو'},
      if (kind == 'PACKAGE') 'package': {'notes': 0, 'exams': 0, 'decks': 7, 'sections': 0, 'questions': 0, 'cards': 711, 'separateToman': 0},
    });

class _Repo implements NotesRepository {
  @override
  Future<NoteDetail> detail(String id) async =>
      NoteDetail.fromJson({'note': {'id': 'd1', 'kind': 'DECK', 'title': 'فصل ۱', 'subject': 'زیست‌شناسی', 'priceToman': 0, 'cardCount': 81, 'comesWithNote': true}, 'sections': []});
  @override
  Future<List<StoreNote>> packages({String? subject, String? search, List<NoteTag> tags = const []}) async => [_bio()];
  @override
  Future<List<StoreNote>> decks({String? subject, String? search, List<NoteTag> tags = const []}) async =>
      [_bio(price: 49000, list: 75000, kind: 'DECK'), _bio(price: 49000, list: 0, kind: 'DECK')];
  @override
  Future<List<StoreNote>> store({String? subject, String? search, bool exams = false, List<NoteTag> tags = const []}) async => [];
  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => [];
  @override
  Future<List<StoreNote>> myDecks() async => [];
  @override
  Future<List<StoreNote>> myPackages() async => [];
  @override
  Future<List<NoteTag>> storeTags({String? subject}) async => [];
  @override
  Future<List<String>> subjects() async => ['زیست‌شناسی'];
  @override
  Future<ReviewBox> box() async => ReviewBox.empty;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A server from before discounts, when [old].
class _Server implements GraphQLRepository {
  _Server({required this.old});
  final bool old;
  final queries = <String>[];

  @override
  Future<Map<String, dynamic>> rawRequest({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    queries.add(query);
    if (old && query.contains('listPriceToman')) throw Exception('Cannot query field "listPriceToman" on type "StoreNote".');
    final note = {'id': 'p', 'kind': 'PACKAGE', 'title': 'x', 'priceToman': 190000, if (!old) 'listPriceToman': 295000};
    return {
      'noteStore': [note],
      'noteDetail': {'note': note, 'sections': []},
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> show(WidgetTester tester, Widget child, {double height = 844, double width = 390}) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    NotesStore.instance.attach(_Repo());
    await tester.pumpWidget(RepaintBoundary(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Directionality(textDirection: TextDirection.rtl, child: child),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async => (await (await boundary.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    File('$dir/discount-$name.png').writeAsBytesSync(bytes!);
  }

  test('the percent is never rounded up, and only a higher price is a discount', () {
    expect(_bio().discountPercent, 35);
    expect(_bio(list: 0).discountPercent, 0);
    expect(_bio(list: 190000).discountPercent, 0);
    expect(_bio(price: 0).discountPercent, 0);
  });

  test('the discount comes from a new server; an old one still sells', () async {
    for (final old in [false, true]) {
      final s = _Server(old: old);
      final repo = NotesRepository(s);
      expect((await repo.packages()).single.listPriceToman, old ? 0 : 295000);
      expect(s.queries.length, old ? 2 : 1);
      final d = await repo.detail('p');
      expect(d.note.priceToman, 190000);
      expect(d.note.listPriceToman, old ? 0 : 295000);
    }
  });

  testWidgets('the buy bar shows both prices, also on a narrow phone', (tester) async {
    for (final width in [390.0, 320.0]) {
      await show(
        tester,
        Scaffold(body: Padding(padding: const EdgeInsets.all(20), child: PackageBuyBar(note: _bio(), buying: false, onBuy: () {}))),
        width: width,
        height: 100,
      );
      expect(find.text('۱۹۰,۰۰۰ تومان'), findsOneWidget);
      expect(tester.widget<Text>(find.text('۲۹۵,۰۰۰')).style!.decoration, TextDecoration.lineThrough);
      expect(find.text('۳۵٪ تخفیف'), findsOneWidget);
      expect(find.text('یک بار، برای همیشه'), findsNothing);
      await shoot(tester, 'bar-${width.toInt()}');
    }
  });

  testWidgets('the store shows the discount on packages and decks that have one', (tester) async {
    await show(tester, const StoreScreen(), height: 1100);
    expect(find.text('۲۹۵,۰۰۰'), findsOneWidget);
    expect(find.text('۱۹۰,۰۰۰'), findsOneWidget);
    expect(find.text('۷۵,۰۰۰'), findsOneWidget);
    expect(find.text('۴۹,۰۰۰'), findsNWidgets(2));
    await shoot(tester, 'store');
  });

  testWidgets('a deck sold only in a package never reads as free', (tester) async {
    final deck = _bio(price: 0, list: 0, kind: 'DECK', only: true);
    await show(tester, Center(child: SizedBox(width: 180, child: StoreNoteTile(note: deck, onTap: () {}))), height: 500);
    expect(find.text('فقط در بسته'), findsOneWidget);
    expect(find.text('رایگان'), findsNothing);
    await shoot(tester, 'package-only');
    // Its page, while no package is on sale: nothing to take.
    await show(tester, const NoteDetailScreen(noteId: 'd1'), height: 1200);
    expect(find.textContaining('برداشتن رایگان'), findsNothing);
    expect(find.byType(PackageBuyBar), findsNothing);
  });
}
