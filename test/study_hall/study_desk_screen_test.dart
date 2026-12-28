import 'dart:io';
import 'dart:ui' as ui;

import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/focus/focus_mode.dart';
import 'package:simo_learn/features/free_study/free_study.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/features/study_hall/hall_avatar_store.dart';
import 'package:simo_learn/features/study_hall/hall_sounds.dart';
import 'package:simo_learn/features/study_hall/study_hall_api.dart';
import 'package:simo_learn/presentation/screens/study_hall/study_desk_screen.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_repository.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';

import '../tasks/support/app_fonts.dart';
import 'aquarium_fixture.dart';

class _FakeTimerRepository extends TaskTimerRepository {
  _FakeTimerRepository(super.graphQLRepository);
  final calls = <String>[];
  @override
  Future<dynamic> startTimedTask(String id) async => calls.add('start $id');
  @override
  Future<dynamic> pauseTimedTask(String id) async => calls.add('pause $id');
  @override
  Future<dynamic> completeTimedTask(String id) async => calls.add('complete $id');
}

/// A phone that still has to allow Do Not Disturb.
class _FocusPhone implements FocusPlatform {
  final off = {FocusNeed.quiet};
  final calls = <String>[];
  @override
  Future<Set<FocusNeed>?> missing() async => {...off};
  @override
  Future<void> open(FocusNeed need) async => off.remove(need);
  @override
  Future<List<PhoneApp>> apps() async => const [];
  @override
  Future<void> start({required bool quiet, required Set<String> apps, required DateTime until}) async => calls.add('start');
  @override
  Future<void> stop() async => calls.add('stop');
}

class _FakeTasks implements TasksApi {
  final tasks = <Map<String, dynamic>>[
    _task(),
    _task(id: 't2', title: 'استوکیومتری', subject: 'شیمی', minutes: 40),
    _task(id: 't3', title: 'تست مشتق', subject: 'ریاضی', minutes: 60, elapsed: 3600, status: 'done'),
  ];
  final added = <String>[];

  @override
  Future<List<Map<String, dynamic>>> fetchSchedule({required Jalali start, required Jalali end}) async => [...tasks];

  @override
  Future<Map<String, dynamic>> createQuickTask(QuickTaskDraft draft) async {
    added.add('${draft.title} ${draft.timedMinutes}');
    final t = _task(id: 't${tasks.length + 1}', title: draft.title, minutes: draft.timedMinutes ?? 30);
    tasks.add(t);
    return t;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Silent implements HallSoundPlayer {
  @override
  Future<void> start(HallSound sound, double volume) async {}
  @override
  Future<void> setVolume(HallSound sound, double volume) async {}
  @override
  Future<void> stop(HallSound sound) async {}
  @override
  Future<void> dispose() async {}
}

Map<String, dynamic> _task({
  String id = 't1',
  String title = 'فصل ۳ حرکت‌شناسی',
  String subject = 'فیزیک',
  int minutes = 120,
  int elapsed = 0,
  String status = 'pending',
}) =>
    {
      'id': id,
      'title': title,
      'type': 'TIMED',
      'subject': subject,
      'tags': [subject],
      'durationSeconds': minutes * 60,
      'elapsedSeconds': elapsed,
      'status': status,
    };

/// [quiet]: few people, so the card shows the day's totals instead of the
/// live count.
Map<String, dynamic> _hall({int today = (4 * 60 + 10) * 60, int total = 48 * 3600, bool quiet = false}) => {
      'studyHall': {
        if (quiet) ...{'together': true, 'todayPeople': 10, 'todayTotalSeconds': 24 * 3600 + 20 * 60},
        'building': 'BETWEEN_4_AND_7',
        'dayStartedAt': '2026-11-26T01:30:00Z',
        'dayEndsAt': '2026-11-27T01:30:00Z',
        'todaySeconds': today,
        'yesterdaySeconds': 3 * 3600,
        'studyingNow': true,
        'capSeconds': 14 * 3600,
        'floors': [
          for (final (i, from, to) in const [(0, 0, 120), (1, 120, 180), (2, 180, 240), (3, 240, 300), (4, 300, 360), (5, 360, 420), (6, 420, 480)])
            {'index': i, 'isRoof': false, 'fromMinutes': from, 'toMinutes': to, 'people': quiet ? 2 + i % 3 : 20 + i, 'studyingNow': quiet && i > 0 ? 0 : 5 - (quiet ? 4 : 0)},
          {'index': 7, 'isRoof': true, 'fromMinutes': 480, 'toMinutes': null, 'people': 4, 'studyingNow': 1},
        ],
        'buildings': [
          {'studyTime': 'UNDER_4_HOURS', 'people': 10},
          {'studyTime': 'BETWEEN_4_AND_7', 'people': 30},
          {'studyTime': 'OVER_7_HOURS', 'people': 5},
        ],
        'studyingNowTotal': 241,
        'myAvatar': null,
        'bestDaySeconds': 5 * 3600,
        'totalSeconds': total,
        // Two waterings this week: +2 (3 h) yesterday, +1 (2:30) before.
        'recentDays': [for (var i = 0; i < 27; i++) 0, 9000, 0, 3 * 3600],
        'neighbors': [
          {'userID': 'u1', 'name': 'سارا', 'avatar': '{"boy":false,"hair":"long","hairColor":5}', 'todaySeconds': 4 * 3600 + 30 * 60, 'studyingNow': true},
          {'userID': 'u2', 'name': 'امیر', 'avatar': null, 'todaySeconds': 4 * 3600 + 5 * 60, 'studyingNow': false},
        ],
      },
    };

/// 22:00 Tehran (night) and 10:00 Tehran (day).
final _night = DateTime.utc(2026, 11, 26, 18, 30);
final _day = DateTime.utc(2026, 11, 26, 6, 30);

void main() {
  setUpAll(loadAppFonts);
  final timer = TaskTimerService.instance;
  tearDown(timer.clear);
  tearDown(() {
    HallAvatarStore.instance.reset();
    StudyHallRepository.cached = null;
    StudyHallRepository.aquariumCache = null;
  });
  final saved = <String>[];
  var today = (4 * 60 + 10) * 60;
  var quietHall = false;
  var total = 48 * 3600;
  var aquarium = aquariumJson();
  final picked = <String>[];
  final hallRepo = StudyHallRepository.withRequest(({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    if (query.contains('pickHallFish')) {
      picked.add(variables['kind'] as String);
      aquarium = aquariumJson(current: variables['kind'] as String, day: 0, fedToday: false);
      return {'pickHallFish': aquarium};
    }
    if (query.contains('hallAquarium')) return {'hallAquarium': aquarium};
    if (query.contains('setHallAvatar')) {
      saved.add(variables['avatar'] as String);
      return {'setHallAvatar': true};
    }
    if (query.contains('studyHallFloor')) {
      return {
        'studyHallFloor': [
          {'userID': 'f1', 'name': 'نگار', 'avatar': '{"boy":false,"hair":"bob"}', 'todaySeconds': 3 * 3600 + 20 * 60, 'studyingNow': true},
          {'userID': 'f2', 'name': 'رضا', 'avatar': null, 'todaySeconds': 3 * 3600 + 5 * 60, 'studyingNow': false},
        ],
      };
    }
    return _hall(today: today, total: total, quiet: quietHall);
  });

  Future<(_FakeTimerRepository, HallSoundMixer, _FakeTasks)> open(WidgetTester tester,
      {bool saver = false, int elapsed = 0, DateTime? clock, Size size = const Size(390, 844), int? unlockSeen, Map<String, dynamic>? task, bool autostart = false, FreeStudyApi? freeStudyApi}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'hall_battery_saver': saver, if (unlockSeen != null) 'hall_unlock_seen_hours': unlockSeen});
    final graphQL = GraphQLRepository(
      Client(link: Link.function((request, [forward]) => const Stream<Response>.empty())),
      tokenStorage: await TokenStorage.create(),
      logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
    );
    final fake = _FakeTimerRepository(graphQL);
    timer.bindRepository(fake);
    final mixer = HallSoundMixer(player: _Silent());
    final tasks = _FakeTasks();
    final at = clock ?? _night;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
      home: StudyDeskScreen(
        task: task ?? _task(elapsed: elapsed),
        onPop: () {},
        autostart: autostart,
        mixer: mixer,
        timer: timer,
        hallRepository: hallRepo,
        tasksApi: tasks,
        freeStudyApi: freeStudyApi,
        clock: () => at,
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return (fake, mixer, tasks);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  testWidgets('from the empty desk, free study asks a length and counts it down', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repo = _CreateRepo(storage);
    await open(tester, task: const {}, freeStudyApi: FreeStudyApi(repo));
    expect(find.byKey(const ValueKey('desk-free')), findsOneWidget);
    tester.widget<FilledButton>(find.byKey(const ValueKey('desk-free'))).onPressed!();
    await settle(tester);
    expect(find.text('چند دقیقه می‌خونی؟'), findsOneWidget);
    // 5 to 150 minutes, every 5.
    for (var m = 5; m <= 150; m += 5) {
      expect(find.byKey(ValueKey('desk-free-minutes-$m')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('desk-free-minutes-155')), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('desk-free-minutes-150')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-free-minutes-150')));
    await settle(tester);
    expect(tester.widget<GestureDetector>(find.ancestor(of: find.byIcon(Icons.add_rounded), matching: find.byType(GestureDetector)).first).onTap, isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('desk-free-minutes-25')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-free-minutes-25')));
    await settle(tester);
    tester.widget<FilledButton>(find.byKey(const ValueKey('desk-free-start'))).onPressed!();
    await settle(tester);
    expect(repo.created.single['durationM'], 25);
    expect(repo.created.single['title'], kFreeStudyTitle);
    expect(timer.activeTaskId, 'free-9');
    expect(timer.isRunning, isTrue);
    // A length set: it counts down like a task, with «تموم کردم» kept.
    expect(find.text('از ۲۵ دقیقه'), findsOneWidget);
    expect(find.text('هر وقت خواستی تمومش کن'), findsNothing);
    expect(find.text('تموم کردم'), findsOneWidget);
    await timer.pause();
    timer.clear();
    await settle(tester);
  });

  testWidgets('an empty desk is only to look at; picking a task starts it', (tester) async {
    await open(tester, task: const {});
    expect(find.byKey(const ValueKey('desk-empty')), findsOneWidget);
    expect(find.text('هنوز تسکی سر میز نیست'), findsOneWidget);
    expect(timer.isRunning, isFalse);

    tester.widget<FilledButton>(find.byKey(const ValueKey('desk-pick-task'))).onPressed!();
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-task-t2')));
    await settle(tester);
    expect(find.byKey(const ValueKey('desk-empty')), findsNothing);
    expect(timer.activeTaskId, 't2');
    expect(timer.isRunning, isTrue);
    await timer.pause();
    timer.clear();
    await settle(tester);
  });

  Future<void> close(WidgetTester tester) async {
    // A running timer ticks; stop it so no periodic timer is left behind.
    timer.clear();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('the camera flies in, then the desk is ready', (tester) async {
    await open(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('desk-camera')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('desk-camera')), findsNothing);
    expect(find.text('میز کار من'), findsOneWidget);
    expect(find.text('شروع'), findsOneWidget);
    expect(find.text('تموم'), findsNothing);
    expect(find.text('تغییر ظاهر'), findsOneWidget);
    await close(tester);
  });

  testWidgets('tapping the camera skips it', (tester) async {
    await open(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('desk-camera')));
    await tester.pump();
    expect(find.byKey(const ValueKey('desk-camera')), findsNothing);
    await close(tester);
  });

  testWidgets('one button: شروع, then توقف', (tester) async {
    final (fake, _, _) = await open(tester, saver: true, elapsed: 600);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.calls, ['start t1']);
    expect(find.text('توقف'), findsOneWidget);
    expect(find.text('تموم'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.calls, ['start t1', 'pause t1']);
    expect(find.text('شروع'), findsOneWidget);
    await close(tester);
  });

  testWidgets('battery saver skips the camera and is remembered', (tester) async {
    await open(tester, saver: true);
    expect(find.byKey(const ValueKey('desk-camera')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('desk-saver')));
    await tester.pump(const Duration(milliseconds: 300));
    expect((await SharedPreferences.getInstance()).getBool('hall_battery_saver'), isFalse);
    await close(tester);
  });

  testWidgets('a quiet hall shows the day so far and everyone\'s time under it', (tester) async {
    quietHall = true;
    addTearDown(() => quietHall = false);
    await open(tester, saver: true);
    expect(find.descendant(of: find.byKey(const ValueKey('desk-studying-now')), matching: find.text('۱۰ نفر')), findsOneWidget);
    expect(find.text('امروز اینجا خوندن'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('desk-crowd-total')), matching: find.text('۲۴:۲۰')), findsOneWidget);
    expect(find.text('ساعت، روی هم'), findsOneWidget);
    // Which سالن holds how many is not on the card.
    expect(find.textContaining('نفر دیگه'), findsNothing);
    await close(tester);
  });

  testWidgets('the card shows the سالن, the way up and the building', (tester) async {
    await open(tester, saver: true);
    expect(find.text('سالن ۴، ۵۰ دقیقه تا سالن ۵'), findsOneWidget);
    // 5 studying on each of seven سالن plus one on the roof.
    expect(find.descendant(of: find.byKey(const ValueKey('desk-studying-now')), matching: find.text('۳۶ نفر')), findsOneWidget);
    expect(find.text('الان دارن می‌خونن'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the phone opens the sounds and plays them on its screen', (tester) async {
    await open(tester, saver: true);
    expect(find.byKey(const ValueKey('desk-phone-playing')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('desk-obj-sound')));
    await settle(tester);
    expect(find.text('صداها'), findsOneWidget);
    expect(find.text('بارون'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hall-sound-switch-rain')));
    await settle(tester);
    expect(find.byKey(const ValueKey('desk-phone-playing')), findsOneWidget);
    await close(tester);
  });

  testWidgets('the books list today and switch the timer to another task', (tester) async {
    final (fake, _, _) = await open(tester, saver: true);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('desk-obj-tasks')));
    await settle(tester);
    expect(find.text('تسک‌های امروز'), findsOneWidget);
    expect(find.text('۱ از ۳'), findsOneWidget);
    expect(find.text('الان'), findsOneWidget);
    expect(find.text('تموم‌شده‌ها'), findsOneWidget);
    // 1 h done (the finished task) of 3:40 planned.
    expect(find.text('۲۷٪'), findsOneWidget);
    expect(find.byKey(const ValueKey('desk-go-tasks')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desk-task-t2')));
    await settle(tester);
    // Was running: pause the old task, start the new one.
    expect(fake.calls, ['start t1', 'pause t1', 'start t2']);
    expect(find.text('شیمی، استوکیومتری'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the tea glass pauses for a break and comes back', (tester) async {
    final (fake, _, _) = await open(tester, saver: true, elapsed: 60);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('desk-obj-break')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-break-start')));
    await settle(tester);
    expect(fake.calls, ['start t1', 'pause t1']);
    expect(find.text('وقت چای'), findsOneWidget);
    expect(find.text('۰۵:۰۰'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desk-break-end')));
    await settle(tester);
    expect(fake.calls, ['start t1', 'pause t1', 'start t1']);
    expect(find.text('توقف'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the bowl holds the growing fish and opens the aquarium', (tester) async {
    aquarium = aquariumJson();
    await open(tester, saver: true);
    await settle(tester);
    // Day 5, and today already reached the goal: day 6.
    expect(find.byKey(const ValueKey('desk-fish-6')), findsOneWidget);
    expect(find.text('آکواریوم'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desk-obj-bowl')));
    await settle(tester);
    expect(find.text('آکواریوم من'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('aq-current')), matching: find.text('بتا')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('aq-stage')), matching: find.text('کوچولو')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('aq-day-count')), matching: find.text('۶')), findsOneWidget);
    expect(find.text('۱ روز تا نوجوون'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a running timer puts an open book in front of you', (tester) async {
    await open(tester, saver: true);
    expect(find.byKey(const ValueKey('desk-book')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await settle(tester);
    expect(find.byKey(const ValueKey('desk-book')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await settle(tester);
    expect(find.byKey(const ValueKey('desk-book')), findsNothing);
    await close(tester);
  });

  testWidgets('a fish left hungry shrinks, and the desk says so once', (tester) async {
    aquarium = aquariumJson(day: 5, fedToday: false, todaySeconds: 0, lastChange: -2, countedUntil: '2026-11-27T01:30:00Z');
    today = 0;
    await open(tester, saver: true);
    await settle(tester);
    expect(find.text('ماهیت ۲ روز کوچیک‌تر شد، چون به هدف درس نرسیدی.'), findsOneWidget);
    expect(find.byKey(const ValueKey('desk-fish-5')), findsOneWidget);
    await close(tester);
    today = (4 * 60 + 10) * 60;
  });

  testWidgets('studying up to the goal feeds the fish live', (tester) async {
    aquarium = aquariumJson(day: 6, fedToday: false, todaySeconds: 3600 + 59 * 60, goalSeconds: 2 * 3600);
    today = 3600 + 59 * 60;
    await open(tester, saver: true);
    await settle(tester);
    expect(find.byKey(const ValueKey('desk-fish-6')), findsOneWidget);
    // The next refresh says today passed 2:00.
    today = 2 * 3600 + 60;
    await tester.pump(const Duration(seconds: 61));
    await settle(tester);
    expect(find.text('ماهیت نوجوون شد!'), findsOneWidget);
    expect(find.byKey(const ValueKey('desk-fish-7')), findsOneWidget);
    await close(tester);
    today = (4 * 60 + 10) * 60;
  });

  testWidgets('an empty bowl asks for a fish; you pick which egg', (tester) async {
    picked.clear();
    aquarium = aquariumJson(current: null, day: 0, countedUntil: '2026-11-28T01:30:00Z');
    await open(tester, saver: true);
    await settle(tester);
    expect(find.text('یه ماهی برای تُنگت انتخاب کن'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desk-obj-bowl')));
    await settle(tester);
    expect(find.text('یه ماهی برای تُنگت'), findsOneWidget);
    // The koi opens only after the betta.
    expect(find.text('بعد از بتا'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('aq-kind-angel')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('aq-pick-go')));
    await settle(tester);
    expect(picked, ['angel']);
    expect(find.text('یه ماهی برای تُنگت انتخاب کن'), findsNothing);
    // Today's 4:10 already passed the goal, so the new egg counts today.
    expect(find.byKey(const ValueKey('desk-fish-1')), findsOneWidget);
    await close(tester);
    aquarium = aquariumJson();
  });

  final moodShots = Platform.environment['SCREENSHOT_DIR'];
  Future<void> moodShot(WidgetTester tester, String name) async {
    if (moodShots == null) return;
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    await tester.runAsync(() async {
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final bytes = await (await b.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
      File('$moodShots/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('Mochi asks for the mood of the day once, and keeps it while studying', (tester) async {
    saved.clear();
    await open(tester, saver: true, clock: _day);
    await settle(tester);
    expect(find.text('امروز حالت چطوره؟'), findsOneWidget);
    await moodShot(tester, 'mood_1_ask');
    await tester.tap(find.byKey(const ValueKey('mood-more')));
    await settle(tester);
    await moodShot(tester, 'mood_2_sheet_empty');
    // Nothing picked yet: nothing to save.
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('mood-save'))).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('mood-sleepy')));
    await tester.pump();
    await moodShot(tester, 'mood_2_sheet');
    await tester.tap(find.byKey(const ValueKey('mood-save')));
    await settle(tester);
    expect(saved.single, contains('"feeling":"sleepy","feelingDay":"2026-11-26"'));
    expect(find.byKey(const ValueKey('desk-mood-bubble')), findsNothing);
    expect(find.text('امروز آروم‌تر پیش می‌ریم'), findsOneWidget);
    await moodShot(tester, 'mood_3_picked');
    await tester.pump(const Duration(seconds: 4));
    await settle(tester);
    expect(find.text('امروز آروم‌تر پیش می‌ریم'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await settle(tester);
    await moodShot(tester, 'mood_4_studying');
    // Tapping yourself changes it any time.
    await tester.tap(find.byKey(const ValueKey('desk-me')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('mood-brave')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('mood-save')));
    await settle(tester);
    expect(HallAvatarStore.instance.avatar.look.feeling, 'brave');
    await close(tester);
  });

  testWidgets('starting without an answer ends the question for the day', (tester) async {
    saved.clear();
    await open(tester, saver: true);
    await settle(tester);
    expect(find.byKey(const ValueKey('desk-mood-bubble')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await settle(tester);
    expect(find.byKey(const ValueKey('desk-mood-bubble')), findsNothing);
    expect(saved, isEmpty);
    expect((await SharedPreferences.getInstance()).getString('hall_mood_asked'), '2026-11-26');
    await close(tester);
  });

  testWidgets('the wardrobe saves free items and only tries locked ones on', (tester) async {
    saved.clear();
    await open(tester, saver: true);
    await tester.tap(find.byKey(const ValueKey('desk-obj-mirror')));
    await settle(tester);
    expect(find.text('کمد موچی'), findsOneWidget);
    expect(find.text('تا الان ۴۸ ساعت خوندی'), findsOneWidget);
    // Job outfits need 70 hours: try one on, saving is not offered.
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-outfit')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-outfit')));
    await settle(tester);
    // Yours first (artist: 40 h of 48), then locked by hours: ninja 50 ... gown 100.
    double y(String id) => tester.getTopLeft(find.byKey(ValueKey('wardrobe-item-outfit-$id'))).dy;
    expect(y('artist'), lessThanOrEqualTo(y('ninja')));
    expect(y('ninja'), lessThan(y('doctor')));
    expect(y('doctor'), lessThan(y('gown')));
    expect(y('denim'), lessThan(y('doctor')));
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-item-outfit-lawyer')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-item-outfit-lawyer')));
    await settle(tester);
    expect(find.byKey(const ValueKey('wardrobe-trying')), findsOneWidget);
    expect(find.text('لباس وکیل'), findsOneWidget);
    expect(find.text('۲۲ ساعت دیگه باز می‌شه'), findsOneWidget);
    expect(find.byKey(const ValueKey('wardrobe-save')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('wardrobe-undo')));
    await settle(tester);
    expect(find.byKey(const ValueKey('wardrobe-trying')), findsNothing);
    // Free and unlocked (beanie: 5 h) items save.
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-item-outfit-sweater')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-item-outfit-sweater')));
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-acc')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-acc')));
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-item-acc-beanie')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-item-acc-beanie')));
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-hair')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-hair')));
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-face-moustache')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-face-moustache')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('wardrobe-save')));
    await settle(tester);
    final look = HallAvatarStore.instance.avatar.look;
    expect((look.outfit, look.acc), ('sweater', 'beanie'));
    expect(look.face, {'moustache'});
    expect(saved.last, contains('"mochi":{'));
    expect(saved.last, contains('"outfit":"sweater"'));
    // Builds before Mochi still find their own fields.
    expect(saved.last, contains('"hair":"short"'));
    await close(tester);
  });

  testWidgets('«بریم بخونیم» on a locked item starts the timer', (tester) async {
    final (fake, _, _) = await open(tester, saver: true);
    await tester.tap(find.byKey(const ValueKey('desk-obj-mirror')));
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-outfit')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-outfit')));
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-item-outfit-poet')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-item-outfit-poet')));
    await settle(tester);
    expect(find.text('لباس شاعر'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('wardrobe-study')));
    await settle(tester);
    expect(fake.calls, ['start t1']);
    expect(HallAvatarStore.instance.avatar.look.outfit, isNot('poet'));
    await close(tester);
  });

  testWidgets('passing 70 hours shows the unlock card once', (tester) async {
    saved.clear();
    total = 70 * 3600 + 60;
    addTearDown(() => total = 48 * 3600);
    await open(tester, saver: true, unlockSeen: 69);
    await settle(tester);
    expect(find.descendant(of: find.byKey(const ValueKey('unlock-title')), matching: find.text('لباس دکتر')), findsOneWidget);
    expect(find.text('با ۷۰ ساعت درس باز شد'), findsOneWidget);
    // The next locked item and how far it is.
    expect(find.byKey(const ValueKey('unlock-next')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('unlock-wear')));
    await settle(tester);
    expect(HallAvatarStore.instance.avatar.look.outfit, 'doctor');
    expect(saved.last, contains('"outfit":"doctor"'));
    await close(tester);
  });

  testWidgets('an unlock waits until the timer stops', (tester) async {
    total = 69 * 3600 + 60;
    addTearDown(() => total = 48 * 3600);
    await open(tester, saver: true, unlockSeen: 69);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await settle(tester);
    // The hall refresh (every minute) brings 70 hours while the timer runs.
    total = 70 * 3600 + 60;
    await tester.pump(const Duration(seconds: 61));
    await settle(tester);
    expect(find.byKey(const ValueKey('unlock-title')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await settle(tester);
    expect(find.byKey(const ValueKey('unlock-title')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('unlock-later')));
    await settle(tester);
    await close(tester);
  });

  testWidgets('earlier study unlocks quietly the first time', (tester) async {
    total = 70 * 3600 + 60;
    addTearDown(() => total = 48 * 3600);
    await open(tester, saver: true);
    await settle(tester);
    expect(find.byKey(const ValueKey('unlock-title')), findsNothing);
    expect((await SharedPreferences.getInstance()).getInt('hall_unlock_seen_hours'), 70);
    await close(tester);
  });

  testWidgets('crossing into the next سالن shows a banner', (tester) async {
    today = 5 * 3600 - 1;
    addTearDown(() => today = (4 * 60 + 10) * 60);
    await open(tester, saver: true, elapsed: 60);
    expect(find.text('سالن ۴، ۱ دقیقه تا سالن ۵'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await tester.pump(const Duration(milliseconds: 100));
    // The timer counts real seconds.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2300)));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('رفتی سالن ۵!'), findsOneWidget);
    await close(tester);
  });

  testWidgets('«شروع مطالعه» in the building comes back to the desk with the timer running', (tester) async {
    final (fake, _, _) = await open(tester, saver: true);
    await tester.tap(find.byKey(const ValueKey('desk-people')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('hall-start')));
    await settle(tester);
    expect(find.byKey(const ValueKey('hall-start')), findsNothing);
    expect(fake.calls, ['start t1']);
    await close(tester);
  });

  testWidgets('the people card opens the building; a سالن lists its people', (tester) async {
    await open(tester, saver: true);
    await tester.tap(find.byKey(const ValueKey('desk-people')));
    await settle(tester);
    expect(find.text('ساختمان طلا'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('hall-floor-2')));
    await settle(tester);
    expect(find.text('نگار'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('floor-person-f1')));
    await settle(tester);
    // This backend answers no card: today and the state still show.
    expect(find.text('۳:۲۰'), findsOneWidget);
    expect(find.text('الان داره می‌خونه'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a small phone still fits the desk and the card', (tester) async {
    await open(tester, saver: true, size: const Size(360, 640));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('desk-toggle')), findsOneWidget);
    await close(tester);
  });

  final shotDir = Platform.environment['SCREENSHOT_DIR'];
  testWidgets('free study starts on opening, and ends with «تموم کردم»', (tester) async {
    final completed = <Map<String, dynamic>>[];
    final sub = timer.completions.listen(completed.add);
    addTearDown(sub.cancel);
    final (fake, _, _) = await open(tester,
        saver: true, autostart: true, task: _task(title: kFreeStudyTitle, minutes: 120, elapsed: 600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.calls, ['start t1']);
    // It counts down to its length; pause and finish instead of stop.
    expect(find.text('هر وقت خواستی تمومش کن'), findsNothing);
    expect(find.text('از ۱۲۰ دقیقه'), findsOneWidget);
    expect(find.text('مکث'), findsOneWidget);
    expect(find.text('تموم کردم'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.calls.last, 'pause t1');
    expect(find.text('ادامه'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('desk-finish')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.calls.last, 'complete t1');
    expect(completed.single['id'], 't1');
    expect(find.text('تسک بعدی'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the first start asks for silence, then the phone is quiet while it runs', (tester) async {
    final before = FocusMode.instance;
    final phone = _FocusPhone();
    SharedPreferences.setMockInitialValues({});
    final focus = FocusMode.instance = FocusMode(timer, phone);
    await focus.attach();
    addTearDown(() {
      focus.detach();
      FocusMode.instance = before;
    });
    final (repo, _, _) = await open(tester, saver: true, autostart: true);
    await settle(tester);
    expect(find.byKey(const ValueKey('focus-ask-open')), findsOneWidget);
    expect(repo.calls, isEmpty);
    await tester.tap(find.byKey(const ValueKey('focus-ask-open')));
    focus.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await settle(tester);
    expect(repo.calls, ['start t1']);
    expect(phone.calls.last, 'start');
    if (shotDir != null) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await settle(tester);
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final png = await tester.runAsync(() async =>
          (await (await b.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      File('$shotDir/desk_focus.png').writeAsBytesSync(png!);
    }
    await tester.tap(find.byKey(const ValueKey('desk-focus')));
    await settle(tester);
    expect(find.text('Mute موقع درس یا آزمون'), findsOneWidget);
    await close(tester);
    await tester.pump();
    expect(phone.calls.last, 'stop');
  });

  for (final (name, clock, on, size) in [
    ('night-off', _night, false, const Size(390, 844)),
    ('night-on', _night, true, const Size(390, 844)),
    ('day-off', _day, false, const Size(390, 844)),
    ('small', _day, false, const Size(360, 640)),
  ]) {
    testWidgets('the app lock has its own button in words on the desk: $name', (tester) async {
      final before = FocusMode.instance;
      SharedPreferences.setMockInitialValues({
        if (on) ...{'focus_lock': true, 'focus_locked_apps': <String>['a', 'b', 'c']},
      });
      final focus = FocusMode.instance = FocusMode(timer, _FocusPhone()..off.clear());
      await focus.attach();
      addTearDown(() {
        focus.detach();
        FocusMode.instance = before;
      });
      await open(tester, saver: true, clock: clock, size: size);
      await settle(tester);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('قفل برنامه‌ها'), findsOneWidget);
      expect(find.text(on ? 'موقع درس، ۳ تا برنامه قفله' : 'روشن کن'), findsOneWidget);
      // In view without scrolling, on small phones too.
      expect(tester.getRect(find.byKey(const ValueKey('focus-lock-button'))).bottom, lessThanOrEqualTo(size.height));
      if (shotDir != null) {
        final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
        final png = await tester.runAsync(() async =>
            (await (await b.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        File('$shotDir/lock_$name.png').writeAsBytesSync(png!);
      }
      await close(tester);
    });
  }

  testWidgets('empty desk screenshot', skip: shotDir == null, (tester) async {
    await open(tester, saver: true, clock: _night, task: const {});
    await settle(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final png = await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$shotDir/desk_empty.png').writeAsBytesSync(png!);
    tester.widget<FilledButton>(find.byKey(const ValueKey('desk-free'))).onPressed!();
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('desk-free-minutes-25')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-free-minutes-25')));
    await settle(tester);
    final png2 = await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$shotDir/desk_free_sheet.png').writeAsBytesSync(png2!);
    await close(tester);
  });

  testWidgets('your companion stands on the desk', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await HallAvatarStore.instance.save(HallAvatar.fallback.copyWith(mochi: const HallMochi(pet: 'owl')));
    await open(tester, saver: true);
    expect(find.byKey(const ValueKey('desk-pet')), findsOneWidget);
    // It never takes the books' taps.
    await tester.tap(find.byKey(const ValueKey('desk-obj-tasks')));
    await settle(tester);
    expect(find.text('استوکیومتری'), findsOneWidget);
    await close(tester);
  });

  testWidgets('premium looks on the desk screenshot', skip: shotDir == null, (tester) async {
    final looks = [
      const HallMochi(color: 5, hair: 'fire', outfit: 'phoenix', acc: 'none', tattoo: 'wildfire', pet: 'fox', wrist: 'blueflame'),
      const HallMochi(color: 4, hair: 'galaxy', hat: 'mooncrown', outfit: 'cosmos', acc: 'none', tattoo: 'galaxyface', pet: 'owl'),
      const HallMochi(color: 2, hair: 'neon', outfit: 'neonjacket', acc: 'none', tattoo: 'circuit', pet: 'robot', wrist: 'plasma'),
      const HallMochi(color: 0, hair: 'blossom', outfit: 'garden', acc: 'butterfly', tattoo: 'blossomface', pet: 'moonbunny'),
      for (final p in ['nightcat', 'penguin', 'panda', 'axolotl', 'cactus', 'ghost', 'simurgh', 'cheetah']) HallMochi(color: p.length % 8, pet: p, acc: 'none'),
    ];
    for (final (i, look) in looks.indexed) {
      timer.clear();
      HallAvatarStore.instance.reset();
      await tester.pumpWidget(const SizedBox());
      SharedPreferences.setMockInitialValues({});
      await HallAvatarStore.instance.save(HallAvatar.fallback.copyWith(mochi: look));
      await open(tester, saver: true, clock: i.isEven ? _night : _day);
      await settle(tester);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await settle(tester);
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final png = await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      File('$shotDir/desk_premium_$i.png').writeAsBytesSync(png!);
    }
    await close(tester);
  });

  testWidgets('a planned task keeps its one button', (tester) async {
    await open(tester, saver: true);
    expect(find.text('تموم کردم'), findsNothing);
    expect(find.text('از ۱۲۰ دقیقه'), findsOneWidget);
    await close(tester);
  });

  testWidgets('free study screenshot', skip: shotDir == null, (tester) async {
    await open(tester, saver: true, clock: _day, autostart: true,
        task: _task(title: kFreeStudyTitle, subject: '', minutes: 120, elapsed: 23 * 60 + 40));
    await settle(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final png = await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$shotDir/8_desk_free.png').writeAsBytesSync(png!);
    await close(tester);
  });

  testWidgets('screenshots', skip: shotDir == null, (tester) async {
    Future<void> shoot(String name) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 100));
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final png = await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      File('$shotDir/$name.png').writeAsBytesSync(png!);
    }

    Future<void> dismiss() async {
      await tester.tapAt(const Offset(20, 240));
      await settle(tester);
    }

    aquarium = aquariumJson(current: null, countedUntil: '2026-11-29T01:30:00Z');
    await open(tester, saver: true, clock: _day);
    await settle(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    await shoot('desk2_empty_bowl');
    timer.clear();
    quietHall = true;
    await tester.pumpWidget(const SizedBox());
    StudyHallRepository.cached = null;
    await open(tester, saver: true);
    await settle(tester);
    await shoot('desk2_quiet_card');
    quietHall = false;
    timer.clear();
    await tester.pumpWidget(const SizedBox());
    StudyHallRepository.cached = null;
    aquarium = aquariumJson();
    StudyHallRepository.aquariumCache = null;
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    var (_, mixer, _) = await open(tester, elapsed: 18 * 60);
    await tester.pump(const Duration(milliseconds: 700));
    await shoot('desk2_camera');
    await tester.pump(const Duration(seconds: 2));
    await mixer.toggle(hallSounds.firstWhere((s) => s.id == 'rain'));
    await tester.tap(find.byKey(const ValueKey('desk-toggle')));
    await settle(tester);
    // The book's SVG decodes off the frame; let it land.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await settle(tester);
    await shoot('desk2_night_running');
    await tester.tap(find.byKey(const ValueKey('desk-obj-tasks')));
    await settle(tester);
    await shoot('desk2_tasks');
    await dismiss();
    await tester.tap(find.byKey(const ValueKey('desk-obj-bowl')));
    await settle(tester);
    await shoot('desk2_aquarium');
    // The aquarium is a page: go back to the desk.
    await tester.tap(find.byKey(const ValueKey('aq-back')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-obj-mirror')));
    await settle(tester);
    await shoot('wardrobe_1_hair');
    for (final id in ['handlebar', 'goatee', 'thickbrows']) {
      await tester.ensureVisible(find.byKey(ValueKey('wardrobe-face-$id')));
      await tester.tap(find.byKey(ValueKey('wardrobe-face-$id')));
      await settle(tester);
    }
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-face-beard')));
    await settle(tester);
    await shoot('wardrobe_1b_face');
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-face-brows-none')));
    await settle(tester);
    await shoot('wardrobe_1c_face');
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-outfit')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-outfit')));
    await settle(tester);
    await shoot('wardrobe_2_outfit');
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-item-outfit-engineer')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('wardrobe-item-outfit-engineer')));
    await settle(tester);
    await shoot('wardrobe_3_tryon');
    await tester.tap(find.byKey(const ValueKey('wardrobe-undo')));
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-acc')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-acc')));
    await settle(tester);
    await shoot('wardrobe_4_acc');
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-tattoo')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-tattoo')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('wardrobe-item-tattoo-heart')));
    await settle(tester);
    await shoot('wardrobe_5_tattoo');
    Future<void> pick(String tab, String item) async {
      await tester.ensureVisible(find.byKey(ValueKey('wardrobe-tab-$tab')));
      await tester.tap(find.byKey(ValueKey('wardrobe-tab-$tab')));
      await settle(tester);
      await tester.ensureVisible(find.byKey(ValueKey('wardrobe-item-$tab-$item')));
      await tester.tap(find.byKey(ValueKey('wardrobe-item-$tab-$item')));
      await settle(tester);
    }

    await pick('hair', 'buns');
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-hair-color-5')));
    await tester.tap(find.byKey(const ValueKey('wardrobe-hair-color-5')));
    await settle(tester);
    await shoot('wardrobe_8_haircolor');
    await pick('hat', 'flowers');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
    await settle(tester);
    await shoot('wardrobe_9_hat');
    await pick('wrist', 'evileye');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
    await settle(tester);
    await shoot('wardrobe_10_wrist');
    await pick('hat', 'viking');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
    await settle(tester);
    await shoot('wardrobe_11_locked_hat');
    await tester.tap(find.byKey(const ValueKey('wardrobe-undo')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('wardrobe-save')));
    await settle(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await settle(tester);
    await shoot('desk2_new_look');
    await tester.tap(find.byKey(const ValueKey('desk-obj-break')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-break-start')));
    await settle(tester);
    await shoot('desk2_break');
    await tester.tap(find.byKey(const ValueKey('desk-break-end')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-people')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await shoot('desk2_building');
    await tester.tap(find.byKey(const ValueKey('hall-floor-3')));
    await settle(tester);
    await shoot('desk2_floor');
    await close(tester);

    (_, mixer, _) = await open(tester, elapsed: 18 * 60, clock: _day);
    await tester.pump(const Duration(seconds: 2));
    await shoot('desk2_day');
    await close(tester);

    total = 70 * 3600 + 60;
    await open(tester, saver: true, unlockSeen: 69);
    await settle(tester);
    // The item measures its edges off the test clock.
    for (var k = 0; k < 3; k++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
    }
    await shoot('wardrobe_6_unlock');
    await tester.tap(find.byKey(const ValueKey('unlock-wear')));
    await settle(tester);
    await shoot('wardrobe_7_doctor_desk');
    total = 48 * 3600;
    await close(tester);
  });
}

class _CreateRepo extends GraphQLRepository {
  _CreateRepo(TokenStorage storage)
      : super(
          Client(link: Link.function((request, [forward]) => const Stream<Response>.empty())),
          tokenStorage: storage,
          logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
        );

  final created = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> rawRequest({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    if (!query.contains('createTask')) return const {};
    final input = variables['input'] as Map<String, dynamic>;
    created.add(input);
    return {
      'createTask': {
        'id': 'free-9',
        'title': input['title'],
        'type': 'TIMED',
        'date': input['date'],
        'durationM': input['durationM'],
        'elapsedSeconds': 0,
        'status': 'TODO',
        'tags': const [],
      },
    };
  }
}
