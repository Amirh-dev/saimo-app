import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/study_hall/hall_aquarium.dart';
import 'package:simo_learn/features/study_hall/study_hall_api.dart';
import 'package:simo_learn/presentation/screens/study_hall/aquarium_screen.dart';

import '../tasks/support/app_fonts.dart';
import 'aquarium_fixture.dart';

class _Server {
  _Server(this.aquarium);
  Map<String, dynamic> aquarium;
  final names = <String>[];
  final picks = <String>[];

  late final repo = StudyHallRepository.withRequest(({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    if (query.contains('nameHallFish')) {
      names.add('${variables['id']}=${variables['name']}');
      return {'nameHallFish': {'id': variables['id'], 'name': variables['name']}};
    }
    if (query.contains('pickHallFish')) {
      picks.add(variables['kind'] as String);
      aquarium = aquariumJson(current: variables['kind'] as String, day: 0, fedToday: false, fish: (aquarium['fish'] as List).cast());
      return {'pickHallFish': aquarium};
    }
    return {'hallAquarium': aquarium};
  });
}

Widget _app(Widget home) => MaterialApp(
      builder: (context, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
      home: home,
    );

void _phone(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _scrollTo(WidgetTester tester, Finder f) =>
    tester.scrollUntilVisible(f.hitTestable(), 150, scrollable: find.byType(Scrollable).first);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

List<Map<String, dynamic>> _many(int n) => [
      for (var i = 0; i < n; i++)
        {'id': 'm$i', 'kind': ['goldfish', 'clown', 'puffer', 'angel', 'betta', 'koi'][i % 6], 'name': '', 'completedAt': '2026-0${1 + i % 9}-10T01:30:00Z'},
    ];

void main() {
  tearDown(() => StudyHallRepository.aquariumCache = null);

  test('stages, tank levels and the shown day', () {
    // A 7-day fish: egg, fry from 1, small from 2, young from 4, grown from 6.
    expect([for (final d in [0, 1, 2, 3, 4, 5, 6, 7]) HallFishStage.of(d, 7).label],
        ['تخم', 'بچه‌ماهی', 'کوچولو', 'کوچولو', 'نوجوون', 'نوجوون', 'بزرگ', 'بزرگ']);
    expect([for (final s in HallFishStage.values) s.from(14)], [0, 1, 3, 7, 12]);
    expect([for (final s in HallFishStage.values) s.from(21)], [0, 1, 5, 11, 17]);
    expect([for (final n in [0, 2, 3, 6, 10, 15, 40]) hallTankLevel(n).level], [1, 1, 2, 3, 4, 5, 5]);
    expect(hallTankLevel(4).nextAt, 6);
    // The betta grows in 14 days; today makes the 14th.
    final aq = HallAquarium.fromJson(aquariumJson(day: 13, fedToday: true));
    expect((aq.growDays, aq.shownDay, aq.stage), (14, 14, HallFishStage.grown));
    // Kinds open one after another, simplest first.
    final open = HallAquarium.fromJson(aquariumJson()).kinds.where((k) => k.unlocked).map((k) => k.id);
    expect(open, ['goldfish', 'clown', 'puffer', 'angel']);
    expect(HallAquarium.fromJson(aquariumJson(current: null)).justFinished?.kind, 'puffer');
  });

  test('the query asks for every field the aquarium reads', () async {
    String? sent;
    final repo = StudyHallRepository.withRequest(({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
      sent = query;
      return {'hallAquarium': aquariumJson()};
    });
    await repo.loadAquarium();
    for (final field in ['days', 'unlocked', 'rarity', 'svg', 'current', 'fedToday', 'goalSeconds', 'reserve', 'lastChange', 'countedUntil', 'completedAt']) {
      expect(sent, contains(field));
    }
  });

  testWidgets('the aquarium shows the fish, the bowl and the food of today', (tester) async {
    _phone(tester);
    final server = _Server(aquariumJson());
    await tester.pumpWidget(_app(AquariumScreen(repository: server.repo, animate: false)));
    await _settle(tester);
    expect(find.text('آکواریوم سطح ۲'), findsOneWidget);
    expect(find.text('۳ ماهی تا بزرگ‌تر شدن'), findsOneWidget);
    for (final id in ['f1', 'f2', 'f3']) {
      expect(find.byKey(ValueKey('aq-fish-$id')), findsOneWidget);
    }
    expect(find.descendant(of: find.byKey(const ValueKey('aq-current')), matching: find.text('بتا')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('aq-stage')), matching: find.text('کوچولو')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('aq-day-count')), matching: find.text('۶')), findsOneWidget);
    expect(find.text('۱ روز تا نوجوون'), findsOneWidget);
    expect(find.text('امروز به هدف رسیدی و ماهیت یه روز بزرگ‌تر شد.'), findsOneWidget);
    expect(find.textContaining('الان: ۱ از ۲'), findsOneWidget);
    // Five stages of this betta; it is at «کوچولو».
    expect(find.descendant(of: find.byKey(const ValueKey('aq-stage-now')), matching: find.text('کوچولو')), findsOneWidget);
    // Owned fish by name, the others still a question mark.
    expect(find.text('نارنجی'), findsOneWidget);
    expect(find.byKey(const ValueKey('aq-missing-koi')), findsOneWidget);
    expect(find.byKey(const ValueKey('aq-missing-clown')), findsNothing);
  });

  testWidgets('a fish can be named from its card', (tester) async {
    _phone(tester);
    final server = _Server(aquariumJson());
    await tester.pumpWidget(_app(AquariumScreen(repository: server.repo, animate: false)));
    await _settle(tester);
    await _scrollTo(tester, find.byKey(const ValueKey('aq-mine-f2')));
    await tester.tap(find.byKey(const ValueKey('aq-mine-f2')));
    await _settle(tester);
    expect(find.textContaining('اومد توی آکواریوم'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('aq-name')), 'دلقکو');
    await tester.tap(find.byKey(const ValueKey('aq-name-save')));
    await _settle(tester);
    expect(server.names, ['f2=دلقکو']);
    expect(find.text('دلقکو'), findsOneWidget);
  });

  testWidgets('feeding: three pinches, then they are full', (tester) async {
    _phone(tester);
    final server = _Server(aquariumJson());
    await tester.pumpWidget(_app(AquariumScreen(repository: server.repo, animate: false)));
    await _settle(tester);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('aq-feed')));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await _settle(tester);
    expect(find.textContaining('سیرن!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('an empty aquarium and a finished fish picking the next egg', (tester) async {
    _phone(tester);
    final server = _Server(aquariumJson(current: null, fish: [
      {'id': 'f1', 'kind': 'goldfish', 'name': '', 'completedAt': '2026-11-28T01:30:00Z'},
    ]));
    await tester.pumpWidget(_app(AquariumScreen(repository: server.repo, animate: false)));
    await _settle(tester);
    expect(find.text('گلدفیش کامل شد!'), findsOneWidget);
    await _scrollTo(tester, find.byKey(const ValueKey('aq-pick')));
    await tester.tap(find.byKey(const ValueKey('aq-pick')));
    await _settle(tester);
    // Only the goldfish is raised: the clown is open, the puffer not yet.
    expect(find.text('بعد از دلقک'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('aq-kind-puffer')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('aq-pick-go')));
    await _settle(tester);
    expect(server.picks, isEmpty);
    await tester.tap(find.byKey(const ValueKey('aq-kind-clown')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('aq-pick-go')));
    await _settle(tester);
    expect(server.picks, ['clown']);
    expect(find.descendant(of: find.byKey(const ValueKey('aq-current')), matching: find.text('دلقک')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('aq-stage')), matching: find.text('تخم')), findsOneWidget);

    final empty = _Server(aquariumJson(day: 0, fedToday: false, fish: const []));
    await tester.pumpWidget(_app(AquariumScreen(key: UniqueKey(), repository: empty.repo, animate: false)));
    await _settle(tester);
    expect(find.textContaining('هنوز ماهی‌ای این‌جا نیست'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('aq-feed')));
    await _settle(tester);
    expect(find.textContaining('ماهیِ تُنگت که بزرگ شد'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  final shotDir = Platform.environment['SCREENSHOT_DIR'];
  testWidgets('screenshots', skip: shotDir == null, (tester) async {
    await tester.runAsync(loadAppFonts);
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> shoot(String name) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final png = await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      File('$shotDir/$name.png').writeAsBytesSync(png!);
    }

    Future<void> show(Map<String, dynamic> aq, String name, {double swim = 3, bool night = false, bool scroll = false}) async {
      final server = _Server(aq);
      await tester.pumpWidget(_app(AquariumScreen(key: UniqueKey(), repository: server.repo)));
      for (var i = 0; i < (swim * 20); i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      if (night) {
        await tester.tap(find.byKey(const ValueKey('aq-lamp')));
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      if (scroll) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -330));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      await shoot(name);
    }

    await show(aquariumJson(), 'aq_1_three');
    await show(aquariumJson(day: 9, fish: _many(7)), 'aq_2_seven');
    await tester.tap(find.byKey(const ValueKey('aq-feed')));
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await shoot('aq_3_feeding');
    await show(aquariumJson(fish: _many(16)), 'aq_4_sixteen_night', night: true);
    await show(aquariumJson(day: 2, fedToday: false, todaySeconds: 3000), 'aq_5_panel', scroll: true);
    await show(aquariumJson(current: null), 'aq_6_finished', scroll: true);
    await tester.tap(find.byKey(const ValueKey('aq-pick')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const ValueKey('aq-kind-angel')));
    await tester.pump(const Duration(milliseconds: 200));
    await shoot('aq_7_pick');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
