import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/card_limit_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart';

import '../tasks/support/app_fonts.dart';

/// The free-card limit in «کارت تازه»: the hint of what's left, the lock
/// before a batch that passes it, the server's refusal, and undo giving room.

class _FakeRepo implements NotesRepository {
  _FakeRepo(this.limits, {this.serverRefuses = false});
  Map<String, FreeCardLimit> limits;
  final bool serverRefuses;
  final made = <Map<String, dynamic>>[];

  @override
  Future<Map<String, FreeCardLimit>> freeCardLimits() async => limits;

  @override
  Future<ReviewItem> createFreeCard(CardDraft draft) async {
    if (serverRefuses) throw const GraphQLRawException('free card limit reached: basic 50');
    made.add(draft.toJson());
    return ReviewItem.fromJson({'id': 'f${made.length}', 'noteID': freeDeckId, 'front': '', 'back': ''});
  }

  @override
  Future<int> deleteReviewCards(List<String> ids) async => ids.length;

  @override
  Future<List<String>> subjects() async => ['فیزیک', 'زیست'];

  @override
  Future<ReviewBox> box() async => NotesStore.instance.box;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _box = ReviewBox(dueToday: 0, total: 0, levels: [0, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, forecast: [0, 0, 0, 0, 0, 0, 0], notes: []);

Map<String, FreeCardLimit> _limits({int basic = 12, int cloze = 47, int picture = 5}) => {
      'basic': FreeCardLimit(used: basic, limit: 50),
      'cloze': FreeCardLimit(used: cloze, limit: 50),
      'occlusion': FreeCardLimit(used: picture, limit: 5),
    };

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
    File('$dir/limit-$name.png').writeAsBytesSync(bytes!);
  }

  Future<void> openSheet(WidgetTester tester, _FakeRepo repo) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    NotesStore.instance.attach(repo);
    NotesStore.instance.set(_box);
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => RepaintBoundary(child: child!),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: Builder(builder: (context) => Center(child: NewCardButton(onTap: () => showFreeCardSheet(context))))),
      ),
    ));
    await tester.tap(find.byType(NewCardButton));
    await tester.pumpAndSettle();
  }

  test('what is left', () {
    expect(const FreeCardLimit(used: 48, limit: 50).left, 2);
    expect(const FreeCardLimit(used: 7, limit: 5).left, 0);
    expect(const FreeCardLimit(used: 7).left, isNull);
    expect(const FreeCardLimit(used: 4, limit: 5).plus(1).left, 0);
    expect(isFreeCardLimitError(const GraphQLRawException('free card limit reached: cloze 50')), isTrue);
    expect(isFreeCardLimitError(Exception('network')), isFalse);
  });

  testWidgets('no hint while plenty are left; none at all with premium', (tester) async {
    await openSheet(tester, _FakeRepo(_limits()));
    expect(find.byType(CardsLeftHint), findsNothing);
    await tester.tap(find.text('روی عکس'));
    await tester.pumpAndSettle();
    expect(find.text('کارت‌های رایگان روی عکس تمام شده'), findsOneWidget);
    await shoot(tester, 'hint-picture');
  });

  testWidgets('premium: no hint, cards are made', (tester) async {
    final repo = _FakeRepo({'basic': const FreeCardLimit(used: 300), 'occlusion': const FreeCardLimit(used: 40)});
    await openSheet(tester, repo);
    await tester.tap(find.text('روی عکس'));
    await tester.pumpAndSettle();
    expect(find.byType(CardsLeftHint), findsNothing);
  });

  testWidgets('blanks: two cards with one free left shows the lock and makes nothing', (tester) async {
    final repo = _FakeRepo(_limits(cloze: 49));
    await openSheet(tester, repo);
    await tester.tap(find.text('جای خالی'));
    await tester.pumpAndSettle();
    expect(find.text('۱ کارت جای خالی رایگان دیگر می‌توانید بسازید'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'میتوکندری انرژی سلول رو به شکل ATP می‌سازه.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('میتوکندری'));
    await tester.tap(find.text('ATP'));
    await tester.pumpAndSettle();
    await shoot(tester, 'hint-blank');
    await tester.tap(find.text('۲ کارت را به جعبه ببرید'));
    await tester.pumpAndSettle();
    expect(repo.made, isEmpty);
    expect(find.byType(CardLimitSheet), findsOneWidget);
    expect(find.text('فقط ۱ کارت جای خالی رایگان مانده'), findsOneWidget);
    expect(find.text('۴۹ از ۵۰'), findsOneWidget);
    await shoot(tester, 'sheet-batch');
    await tester.tap(find.text('باشه'));
    await tester.pumpAndSettle();
    expect(find.byType(CardLimitSheet), findsNothing);

    // «همه در یک کارت» makes one card: it fits.
    await tester.tap(find.text('همه در یک کارت'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('به جعبه ببرید'));
    await tester.pumpAndSettle();
    expect(repo.made.length, 1);
  });

  testWidgets('the last free card, then the lock; undo gives the room back', (tester) async {
    final repo = _FakeRepo(_limits(basic: 49));
    await openSheet(tester, repo);
    Future<void> write() async {
      await tester.enterText(find.byType(TextField).at(0), 'یکای شتاب');
      await tester.enterText(find.byType(TextField).at(1), 'متر بر مجذور ثانیه');
      await tester.pumpAndSettle();
    }

    await write();
    await tester.tap(find.text('ساختن و بعدی'));
    await tester.pumpAndSettle();
    expect(repo.made.length, 1);
    expect(find.text('کارت‌های رایگان سؤال و جواب تمام شده'), findsOneWidget);

    await write();
    await tester.tap(find.text('ساختن و بعدی'));
    await tester.pumpAndSettle();
    expect(repo.made.length, 1);
    expect(find.text('کارت‌های رایگان سؤال و جواب تمام شد'), findsOneWidget);
    expect(find.text('۵۰ از ۵۰'), findsOneWidget);
    await shoot(tester, 'sheet');
    await tester.tap(find.text('باشه'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('برگرداندن'));
    await tester.pumpAndSettle();
    expect(find.text('۱ کارت سؤال و جواب رایگان دیگر می‌توانید بسازید'), findsOneWidget);
  });

  testWidgets('the server refuses (the phone was behind): the lock shows', (tester) async {
    final repo = _FakeRepo(_limits(basic: 20), serverRefuses: true);
    await openSheet(tester, repo);
    repo.limits = _limits(basic: 50);
    await tester.enterText(find.byType(TextField).at(0), 'یکای شتاب');
    await tester.enterText(find.byType(TextField).at(1), 'متر بر مجذور ثانیه');
    await tester.pumpAndSettle();
    await tester.tap(find.text('به جعبه ببرید'));
    await tester.pumpAndSettle();
    expect(find.byType(CardLimitSheet), findsOneWidget);
    expect(find.text('کارت‌های رایگان سؤال و جواب تمام شد'), findsOneWidget);
  });
}
