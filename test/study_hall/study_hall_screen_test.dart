import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_feeling.dart';
import 'package:simo_learn/features/study_hall/study_hall_api.dart';
import 'package:simo_learn/presentation/screens/study_hall/buildings_screen.dart';
import 'package:simo_learn/presentation/screens/study_hall/hall_people.dart';
import 'package:simo_learn/presentation/screens/study_hall/observatory_screen.dart';
import 'package:simo_learn/presentation/screens/study_hall/study_hall_screen.dart';

import '../tasks/support/app_fonts.dart';

Map<String, dynamic> _hallJson({
  String building = 'BETWEEN_4_AND_7',
  int today = (4 * 60 + 10) * 60,
  int yesterday = 3 * 3600,
  bool studying = false,
  bool together = false,
  bool oldBackend = false,
}) {
  if (together) return _quietJson(today: today, studying: studying);
  final bands = {
    'UNDER_4_HOURS': [0, 60, 120, 180, 240],
    'BETWEEN_4_AND_7': [0, 120, 180, 240, 300, 360, 420, 480],
    // Before Dec 2026 the top building had floors up to the 14 h cap.
    'OVER_7_HOURS': oldBackend ? [0, 240, 360, 480, 600, 720, 840] : [0, 240, 360, 420, 480],
  }[building]!;
  final roof = !(oldBackend && building == 'OVER_7_HOURS');
  final floors = <Map<String, dynamic>>[];
  for (var i = 0; i < bands.length - 1; i++) {
    floors.add({'index': i, 'isRoof': false, 'fromMinutes': bands[i], 'toMinutes': bands[i + 1], 'people': 40 + i * 13, 'studyingNow': 3 + i, 'totalSeconds': (100 + i) * 3600});
  }
  if (roof) floors.add({'index': floors.length, 'isRoof': true, 'fromMinutes': bands.last, 'toMinutes': null, 'people': 12, 'studyingNow': 4});
  return {
    'studyHall': {
      'building': building,
      'dayStartedAt': '2026-11-26T01:30:00Z',
      'dayEndsAt': '2026-11-27T01:30:00Z',
      'todaySeconds': today,
      'yesterdaySeconds': yesterday,
      'studyingNow': studying,
      'capSeconds': 14 * 3600,
      'floors': floors,
      'buildings': [
        {'studyTime': 'UNDER_4_HOURS', 'people': 5120},
        {'studyTime': 'BETWEEN_4_AND_7', 'people': 2604},
        {'studyTime': 'OVER_7_HOURS', 'people': 704},
      ],
    },
  };
}

/// A quiet day in the shared building: few people, most of them gone home.
Map<String, dynamic> _quietJson({int today = (4 * 60 + 10) * 60, bool studying = false}) {
  const bands = [0, 60, 120, 240, 360, 480];
  const people = [5, 4, 3, 2, 1, 1], live = [1, 0, 1, 0, 0, 0];
  const seconds = [
    [1200, 2700, 1500, 3000, 900],
    [6000, 4500, 5100, 4200],
    [600, 10800, 9000],
    [16200],
    [23400],
    [32400],
  ];
  final hall = _hallJson(today: today, studying: studying)['studyHall'] as Map<String, dynamic>;
  return {
    'studyHall': {
      ...hall,
      'together': true,
      'todayPeople': 16,
      'todayTotalSeconds': 41 * 3600,
      'floors': [
        for (var i = 0; i < 6; i++)
          {'index': i, 'isRoof': i == 5, 'fromMinutes': bands[i], 'toMinutes': i == 5 ? null : bands[i + 1], 'people': people[i], 'studyingNow': live[i], 'seconds': seconds[i]},
      ],
    },
  };
}

/// People who picked a mood today; the ninth did not.
const _moodNames = ['نگار', 'آرین', 'مهسا', 'پارسا', 'ستایش', 'امیر', 'سارا', 'کیان', 'هلیا', 'رضا', 'یلدا'];
const _moods = ['happy', 'excited', 'love', 'brave', 'sad', 'naughty', 'sleepy', 'bored', '', 'angry', 'shy'];
String _moodLook(String mood, int color) =>
    '{"mochi":{"color":$color,"feeling":"$mood","feelingDay":"${hallDayKey(DateTime.now())}"}}';
Map<String, dynamic> _moodPerson(int i) => {
      'userID': 'p$i',
      'name': _moodNames[i],
      'avatar': _moodLook(_moods[i], i % 6),
      'todaySeconds': 4 * 3600 + 420 * i,
      'studyingNow': i < 5,
    };

class _Server {
  _Server(this.hall);
  Map<String, dynamic> hall;
  final moves = <String>[];

  /// How many others a floor has, and the offsets its pages were asked at.
  int floorOthers = 3;

  /// Today's study of the first person a floor page lists.
  int floorSeconds = 4 * 3600;
  final offsets = <int>[];

  /// The floor lists [_moodPerson]s instead.
  bool moods = false;

  /// The card of whoever is tapped; null behaves like an older backend.
  Map<String, dynamic>? profile = {
    'sessionSeconds': 45 * 60,
    'weekDays': [3600, 7200, 0, 3600, 5 * 3600, 0, 4 * 3600],
    'totalSeconds': 214 * 3600,
    'fishCount': 3,
    'lastFish': 'ماهی فرشته',
  };
  final profiled = <String?>[];

  late final repo = StudyHallRepository.withRequest(({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    if (query.contains('updateProfile')) {
      final to = (variables['input'] as Map)['studyTime'] as String;
      moves.add(to);
      hall = _hallJson(building: to, today: hall['studyHall']['todaySeconds'] as int);
      return {'updateProfile': {'id': 'me', 'studyTime': to}};
    }
    if (query.contains('studyHallProfile')) {
      profiled.add(variables['userID'] as String?);
      if (profile == null) throw Exception('unknown field');
      return {'studyHallProfile': profile};
    }
    if (query.contains('studyHallFloor')) {
      final from = variables['offset'] as int;
      offsets.add(from);
      if (moods) return {'studyHallFloor': [for (var i = from; i < _moodNames.length; i++) _moodPerson(i)]};
      return {
        'studyHallFloor': [
          for (var i = from; i < floorOthers && i < from + 60; i++)
            {
              'userID': 'p$i',
              'name': i == 0 ? 'نگار' : 'نفر $i',
              'avatar': i == 0 ? '{"mochi":{"outfit":"doctor"}}' : null,
              'todaySeconds': floorSeconds + 60 * (i % 50) * (floorSeconds > 4 * 3600 ? 9 : 1),
              'studyingNow': i < 2,
            },
        ],
      };
    }
    return hall;
  });
}

Widget _app(Widget home) => MaterialApp(
      builder: (context, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
      home: home,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows today: my floor, its band and the next goal', (tester) async {
    final server = _Server(_hallJson());
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hall-floor')), findsOneWidget);
    expect(find.text('سالن ۴'), findsWidgets);
    expect(find.text('۴ تا ۵ ساعت مطالعه'), findsWidgets);
    expect(find.text('۵۰ دقیقه تا سالن ۵'), findsOneWidget);
    expect(find.text('دیروز: سالن ۳'), findsOneWidget);
    expect(find.text('ساختمان طلا'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('yesterday is marked as yours, and not at all without study', (tester) async {
    await tester.pumpWidget(_app(StudyHallScreen(repository: _Server(_hallJson()).repo)));
    await tester.pumpAndSettle();
    expect(find.text('دیروزِ تو'), findsOneWidget);
    // It sits in the floor-name column, left of every window.
    final building = tester.getRect(find.byKey(const ValueKey('hall-floor-0')));
    expect(tester.getRect(find.text('دیروزِ تو')).right, lessThan(building.left + 100));

    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: _Server(_hallJson(yesterday: 0)).repo)));
    await tester.pumpAndSettle();
    expect(find.text('دیروزِ تو'), findsNothing);
    expect(find.textContaining('دیروز'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a crowded floor ends in a window that counts the rest', (tester) async {
    await tester.pumpWidget(_app(StudyHallScreen(repository: _Server(_hallJson()).repo)));
    await tester.pumpAndSettle();
    // Ground floor, 40 people: nine windows and the rest.
    expect(find.descendant(of: find.byKey(const ValueKey('hall-more-0')), matching: find.text('+۳۱')), findsOneWidget);
    // My floor, 79 people: me, eight windows and the rest.
    expect(find.descendant(of: find.byKey(const ValueKey('hall-more-3')), matching: find.text('+۷۰')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    final quiet = _Server(_hallJson(together: true));
    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: quiet.repo)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hall-more-0')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the building starts a session: it closes asking for the timer', (tester) async {
    for (final (studying, label) in const [(false, 'شروع مطالعه'), (true, 'برگرد سر میزم')]) {
      final server = _Server(_hallJson(studying: studying));
      bool? result;
      await tester.pumpWidget(_app(Builder(
        key: UniqueKey(),
        builder: (context) => TextButton(
          onPressed: () async => result = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => StudyHallScreen(repository: server.repo)),
          ),
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hall-start')));
      await tester.pumpAndSettle();
      expect(result, isTrue);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a floor list: its totals, who studies now, and more pages past 60', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server(_hallJson())..floorOthers = 65;
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('hall-me')));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byKey(const ValueKey('person-name')))).pop();
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('سالن ۳').first));
    await tester.pumpAndSettle();
    // Floor 3: 66 people, 5 of them studying, 102 hours together.
    expect(find.byKey(const ValueKey('floor-stat-people')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('floor-stat-people')), matching: find.text('۶۶')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('floor-stat-live')), matching: find.text('۵')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('floor-stat-hours')), matching: find.text('۱۰۲')), findsOneWidget);
    expect(find.text('الان دارن می‌خونن'), findsOneWidget);
    expect(find.text('امروز خوندن'), findsOneWidget);
    expect(server.offsets, [0]);

    await tester.scrollUntilVisible(find.byKey(const ValueKey('floor-more')), 400,
        scrollable: find.descendant(of: find.byKey(const ValueKey('floor-list')), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.byKey(const ValueKey('floor-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('floor-more')));
    await tester.pumpAndSettle();
    expect(server.offsets, [0, 60]);
    expect(find.byKey(const ValueKey('floor-more')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a person card: continuous time, week, total, outfit and fish', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server(_hallJson());
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo)));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('سالن ۳').first));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('floor-person-p0')));
    await tester.pumpAndSettle();
    expect(server.profiled, ['p0']);
    expect(find.text('الان داره می‌خونه، ۴۵ دقیقه پیوسته'), findsOneWidget);
    expect(find.text('۴:۰۰'), findsWidgets);
    expect(find.text('۱۳'), findsOneWidget); // hours in 7 days
    expect(find.text('۲۱۴'), findsOneWidget);
    expect(find.text('۵ پنجرهٔ روشن'), findsOneWidget);
    expect(find.text('لباس دکتر'), findsOneWidget);
    expect(find.text('با ۷۰ ساعت باز شده'), findsOneWidget);
    expect(find.text('۳ ماهی در آکواریوم'), findsOneWidget);
    expect(find.text('آخری: ماهی فرشته'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    // An older backend: the card still shows today.
    final old = _Server(_hallJson())..profile = null;
    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: old.repo)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('hall-me')));
    await tester.pumpAndSettle();
    expect(old.profiled, [null]);
    expect(find.text('۴:۱۰'), findsWidgets);
    expect(find.byKey(const ValueKey('person-week')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a lively building says how many study right now', (tester) async {
    final server = _Server(_hallJson());
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo)));
    await tester.pumpAndSettle();
    // 3+4+…+9 on the floors and 4 on the roof.
    expect(find.text('۴۶ نفر الان دارن می‌خونن'), findsOneWidget);
    expect(find.byKey(const ValueKey('hall-buildings')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a quiet day: one shared building, the day so far, hours on the windows of those who left', (tester) async {
    final server = _Server(_hallJson(together: true));
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo)));
    await tester.pumpAndSettle();
    expect(find.text('سالن مطالعهٔ سایمو'), findsOneWidget);
    expect(find.text('همه با هم، امروز تا ۵ صبح'), findsOneWidget);
    // Two studying now is too thin to show; the day is not.
    expect(find.text('امروز ۱۶ نفر اینجا خوندن'), findsOneWidget);
    expect(find.text('۴۱ ساعت روی هم'), findsOneWidget);
    expect(find.textContaining('الان دارن می‌خونن'), findsNothing);
    // Nowhere to move to while everyone shares one building.
    expect(find.byKey(const ValueKey('hall-buildings')), findsNothing);
    expect(find.byKey(const ValueKey('hall-together-note')), findsNothing);
    // Ground floor: one studying, four gone home with their hours.
    expect(find.byKey(const ValueKey('hall-window-0-1')), findsOneWidget);
    expect(find.text('۰:۴۵'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the first one of the day is told so', (tester) async {
    final json = _hallJson(together: true);
    (json['studyHall'] as Map<String, dynamic>)['todayPeople'] = 1;
    (json['studyHall'] as Map<String, dynamic>)['todayTotalSeconds'] = 1500;
    final hall = StudyHall.fromJson(json['studyHall'] as Map<String, dynamic>);
    expect(hall.crowd, (text: 'اولین نفر امروزی', extra: '', live: false));
  });

  testWidgets('a running timer climbs to the next floor live', (tester) async {
    var now = DateTime(2026, 11, 26, 20);
    final server = _Server(_hallJson(today: (4 * 60 + 58) * 60, studying: true));
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo, clock: () => now)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hall-floor')).evaluate().single.widget, isA<Widget>());
    expect(find.text('سالن ۴'), findsWidgets);

    now = now.add(const Duration(minutes: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('رفتی سالن ۵!'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('سالن ۵'), findsWidgets);
    expect(find.text('۵ تا ۶ ساعت مطالعه'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the roof offers the next building and moves there', (tester) async {
    final server = _Server(_hallJson(today: (8 * 60 + 5) * 60));
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo)));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('از ساختمان طلا جلو زدی!'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('roof-move')));
    await tester.pumpAndSettle();
    expect(server.moves, ['OVER_7_HOURS']);
    expect(find.text('ساختمان الماس'), findsWidgets);
    // 8:05 in the top building is its observatory, which says hello once.
    expect(find.byKey(const ValueKey('observatory-arrived')), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('observatory-arrived')))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('observatory-name')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('«فعلاً همین‌جا» stops the question for a week', (tester) async {
    final server = _Server(_hallJson(today: (8 * 60 + 5) * 60));
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo)));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('roof-stay')));
    await tester.pumpAndSettle();
    expect(server.moves, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('hall_roof_declined_until'), isNotNull);

    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: server.repo)));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('از ساختمان طلا جلو زدی!'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the buildings page moves once a day', (tester) async {
    final server = _Server(_hallJson());
    final hall = StudyHall.fromJson(server.hall['studyHall'] as Map<String, dynamic>);
    HallBuilding? moved;
    await tester.pumpWidget(_app(Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async => moved = await Navigator.of(context).push<HallBuilding>(
              MaterialPageRoute(builder: (_) => HallBuildingsScreen(hall: hall, repository: server.repo)),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('تو اینجایی'), findsOneWidget);
    expect(find.text('۷۰۴ نفر امروز'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('hall-building-UNDER_4_HOURS')));
    await tester.pumpAndSettle();
    expect(find.text('بری ساختمان نقره؟'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('move-yes')));
    await tester.pumpAndSettle();
    expect(server.moves, ['UNDER_4_HOURS']);
    expect(moved, HallBuilding.under4);
    expect(await hallMovedToday(hall.dayStartedAt), isTrue);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('hall-building-OVER_7_HOURS')));
    await tester.pumpAndSettle();
    expect(find.text('امروز یه بار عوض کردی'), findsOneWidget);
  });

  test('floors follow the bands; the top building ends in the observatory', () {
    final mid = StudyHall.fromJson(_hallJson()['studyHall'] as Map<String, dynamic>);
    expect(mid.hasRoof, isTrue);
    expect(mid.observatory, isFalse);
    expect(hallFloorName(mid.floors.last), 'پشت‌بوم');
    expect(mid.floorFor(0), 0);
    expect(mid.floorFor(7200), 1);
    expect(mid.floorFor(8 * 3600), 7);
    final top = StudyHall.fromJson(_hallJson(building: 'OVER_7_HOURS')['studyHall'] as Map<String, dynamic>);
    expect(top.observatory, isTrue);
    expect(top.floorFor(7 * 3600 + 59 * 60), 3);
    expect(top.floorFor(8 * 3600), 4);
    expect(top.floorFor(14 * 3600), 4);
    expect(hallFloorName(top.floors.last), 'تالار ستارگان');
    expect(hallClimbText(top.floors.last), 'رسیدی به تالار ستارگان!');
    expect(HallBuilding.top.next, isNull);
    // The shared building's roof is the observatory too.
    expect(StudyHall.fromJson(_hallJson(together: true)['studyHall'] as Map<String, dynamic>).observatory, isTrue);
    // An older backend's top building still stops at the cap, with no roof.
    final old = StudyHall.fromJson(_hallJson(building: 'OVER_7_HOURS', oldBackend: true)['studyHall'] as Map<String, dynamic>);
    expect(old.hasRoof || old.observatory, isFalse);
    expect(old.floorFor(14 * 3600), 5);
  });

  testWidgets('the observatory: one bench, hours shown, a hello once a day, everybody inside', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final json = _hallJson(building: 'OVER_7_HOURS', today: (8 * 60 + 20) * 60);
    final hall = json['studyHall'] as Map<String, dynamic>;
    hall['fullDays'] = 12;
    (hall['floors'] as List).last
      ..['people'] = 41
      ..['seconds'] = [9 * 3600, 8 * 3600 + 300, 11 * 3600];
    hall['neighbors'] = [
      for (var i = 0; i < 3; i++) {'userID': 'n$i', 'name': 'نفر $i', 'avatar': null, 'todaySeconds': (9 + i) * 3600, 'studyingNow': i == 0},
    ];
    final server = _Server(json)..floorOthers = 40;
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo)));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    // Arriving: once per hall day, with today's numbers.
    expect(find.text('رسیدی به تالار ستارگان!'), findsOneWidget);
    expect(find.text('۴۱'), findsOneWidget);
    expect(find.text('۱۲'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('observatory-open')));
    await tester.pumpAndSettle();

    // Inside: you first, then everybody from the floor query, never ranked.
    expect(find.byKey(const ValueKey('observatory-me')), findsOneWidget);
    expect(find.text('نگار'), findsOneWidget);
    expect(find.text('امشب ۴۱ نفر این‌جا هستن؛ ۴ نفر الان دارن می‌خونن'), findsOneWidget);
    expect(server.offsets, [0]);
    await tester.tap(find.byKey(const ValueKey('observatory-back')));
    await tester.pumpAndSettle();

    // The building: tonight's stars, the dome's name, faces with their hours,
    // the rest as a number and the card's line.
    expect(find.text('امشب ۴۱ ستاره بالای ساختمون روشنه'), findsOneWidget);
    expect(find.byKey(const ValueKey('observatory-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('observatory-face-n0')), findsOneWidget);
    expect(find.text('۹:۰۰'), findsOneWidget);
    expect(find.text('ستاره‌ی تو'), findsOneWidget);
    expect(find.byKey(const ValueKey('observatory-more')), findsOneWidget);
    expect(find.text(observatoryLine), findsOneWidget);
    expect(find.text('تالار ستارگان'), findsWidgets);

    // Opening the building again the same day: no second hello.
    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: server.repo)));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('رسیدی به تالار ستارگان!'), findsNothing);
    // Tapping the dome opens it.
    await tester.tap(find.byKey(const ValueKey('observatory-name')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(ObservatoryScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  test('observatory counts read naturally for one person', () {
    expect(observatoryCount(1, 1), 'امشب یک نفر این‌جاست؛ یک نفر الان داره می‌خونه');
    expect(observatoryCount(1, 0), 'امشب یک نفر این‌جاست');
    expect(observatoryCount(41, 9), 'امشب 41 نفر این‌جا هستن؛ 9 نفر الان دارن می‌خونن');
    expect(observatoryStarsText(1), 'امشب یک ستاره بالای ساختمون روشنه');
  });

  test('an older backend without fullDays still opens the building', () async {
    final asked = <String>[];
    final repo = StudyHallRepository.withRequest(({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
      asked.add(query);
      if (query.contains('fullDays')) throw Exception('Cannot query field "fullDays" on type "StudyHall".');
      if (query.contains('hallWardrobe')) throw Exception('no wardrobe');
      return _hallJson();
    });
    final hall = await repo.load();
    expect(hall.fullDays, 0);
    expect(asked.where((q) => q.contains('studyHall(')).length, 2);
  });

  test('every avatar part renders to an SVG string', () {
    for (final hair in hallHairs) {
      for (final eyes in ['sparkle', 'calm', 'happy', 'wink', 'sharp', 'focus']) {
        final svg = hallAvatarSvg(HallAvatar(hair: hair, eyes: eyes, beard: 'beard', accessories: const {'glasses', 'cap', 'earrings'}));
        expect(svg, startsWith('<svg'));
        expect(svg, isNot(contains('null')));
      }
    }
  });

  final shotDir = Platform.environment['SCREENSHOT_DIR'];
  testWidgets('the mood of the day is said in words: on the floor list and on the card', (tester) async {
    if (shotDir != null) await tester.runAsync(loadAppFonts);
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> shoot(String name) async {
      if (shotDir == null) return;
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump();
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final png = await tester.runAsync(
          () async => (await (await b.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      File('$shotDir/$name.png').writeAsBytesSync(png!);
    }

    final json = _hallJson(studying: true);
    final h = json['studyHall'] as Map<String, dynamic>;
    h['avatar'] = _moodLook('excited', 1);
    h['neighbors'] = [for (var i = 0; i < 6; i++) _moodPerson(i)];
    await tester.pumpWidget(_app(StudyHallScreen(repository: (_Server(json)..moods = true).repo)));
    await tester.pumpAndSettle();
    await shoot('mood_building');
    await tester.tapAt(tester.getCenter(find.text('سالن ۳').first));
    await tester.pumpAndSettle();
    Finder on(String id, String text) => find.descendant(of: find.byKey(ValueKey('floor-person-$id')), matching: find.text(text));
    expect(on('p1', 'ذوق‌زده'), findsOneWidget);
    expect(on('p7', 'بی‌حوصله'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('floor-person-p8')), matching: find.byType(HallMoodPill)), findsNothing);
    await shoot('mood_floor');
    await tester.tap(find.byKey(const ValueKey('floor-person-p1')));
    await tester.pumpAndSettle();
    expect(find.text('امروز ذوق‌زده‌ست'), findsOneWidget);
    await shoot('mood_person');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('screenshots', skip: shotDir == null, (tester) async {
    await tester.runAsync(loadAppFonts);
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> shoot(String name) async {
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final png = await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      File('$shotDir/$name.png').writeAsBytesSync(png!);
    }

    final server = _Server(_hallJson(studying: true));
    await tester.pumpWidget(_app(StudyHallScreen(repository: server.repo)));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot('hall_building');
    server.floorOthers = 40;
    await tester.tapAt(tester.getCenter(find.text('سالن ۳').first));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot('hall_floor');
    await tester.tap(find.byKey(const ValueKey('floor-person-p0')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot('hall_person');
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    final quiet = _Server(_hallJson(together: true, today: 25 * 60));
    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: quiet.repo)));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot('hall_quiet');
    final quietMid = _Server(_hallJson(together: true));
    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: quietMid.repo)));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot('hall_quiet_mid');
    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: server.repo)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('hall-buildings')));
    await tester.pumpAndSettle();
    await shoot('hall_buildings');
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    final roof = _Server(_hallJson(today: (8 * 60 + 5) * 60));
    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: roof.repo)));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot('hall_roof');

    // The observatory: the hello, inside, then the building.
    final obs = _hallJson(building: 'OVER_7_HOURS', today: (8 * 60 + 20) * 60);
    final oh = obs['studyHall'] as Map<String, dynamic>;
    oh['fullDays'] = 12;
    (oh['floors'] as List).last
      ..['people'] = 41
      ..['studyingNow'] = 9;
    const looks = ['{"mochi":{"outfit":"doctor","color":2}}', '{"mochi":{"hair":"curly","color":4}}', '{"mochi":{"acc":"glasses","color":0}}', '{"mochi":{"hat":"beanie","color":3}}', '{"mochi":{"color":5}}', '{"mochi":{"outfit":"tee","color":1}}'];
    oh['neighbors'] = [
      for (var i = 0; i < 6; i++)
        {'userID': 'n$i', 'name': ['نگار', 'آرین', 'مهسا', 'پارسا', 'ستایش', 'امیر'][i], 'avatar': looks[i], 'todaySeconds': [9 * 3600 + 600, 8 * 3600 + 300, 11 * 3600 + 2400, 8 * 3600 + 3000, 10 * 3600 + 900, 8 * 3600 + 1800][i], 'studyingNow': i.isEven},
    ];
    final obsServer = _Server(obs)
      ..floorOthers = 40
      ..floorSeconds = 8 * 3600 + 600;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(StudyHallScreen(key: UniqueKey(), repository: obsServer.repo)));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot('hall_observatory_hello');
    await tester.tap(find.byKey(const ValueKey('observatory-open')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot('hall_observatory_inside');
    await tester.tap(find.byKey(const ValueKey('observatory-back')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot('hall_observatory');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
