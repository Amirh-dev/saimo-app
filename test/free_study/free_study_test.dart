import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/dashboard/dashboard_repository.dart';
import 'package:simo_learn/features/free_study/free_study.dart';
import 'package:simo_learn/presentation/screens/dashboard/free_study_card.dart';
import 'package:simo_learn/presentation/screens/tasks/task_report_popup.dart';
import 'package:simo_learn/presentation/screens/tasks/task_report_prompt.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_repository.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';

import '../tasks/support/app_fonts.dart';

/// Answers raw requests from memory and remembers them.
class _Repo extends GraphQLRepository {
  _Repo(TokenStorage storage)
      : super(
          Client(link: Link.function((request, [forward]) => const Stream<Response>.empty())),
          tokenStorage: storage,
          logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
        );

  final requests = <({String query, Map<String, dynamic> variables})>[];

  Iterable<Map<String, dynamic>> inputs(String name) => requests
      .where((r) => r.query.contains(name))
      .map((r) => (r.variables['input'] as Map<String, dynamic>?) ?? r.variables);

  @override
  Future<Map<String, dynamic>> rawRequest({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    requests.add((query: query, variables: variables));
    if (query.contains('createTask')) {
      final input = variables['input'] as Map<String, dynamic>;
      return {
        'createTask': {
          'id': 'free-1',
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
    if (query.contains('updateTask')) return {'updateTask': {'id': variables['id']}};
    if (query.contains('deleteTask')) return {'deleteTask': true};
    return const {};
  }
}

class _TimerRepo extends TaskTimerRepository {
  _TimerRepo(super.graphQLRepository);
  final calls = <String>[];
  @override
  Future<dynamic> startTimedTask(String id) async => calls.add('start $id');
  @override
  Future<dynamic> pauseTimedTask(String id) async => calls.add('pause $id');
  @override
  Future<dynamic> completeTimedTask(String id) async => calls.add('complete $id');
}

Map<String, dynamic> _free({int minutes = kFreeStudyBlockMinutes, int elapsed = 0, String status = 'pending'}) => {
      'id': 'free-1',
      'title': kFreeStudyTitle,
      'type': 'TIMED',
      'durationSeconds': minutes * 60,
      'elapsedSeconds': elapsed,
      'status': status,
    };

void main() {
  setUpAll(loadAppFonts);
  final timer = TaskTimerService.instance;
  tearDown(timer.clear);

  late _Repo repo;
  late _TimerRepo timerRepo;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repo = _Repo(await TokenStorage.create());
    timerRepo = _TimerRepo(repo);
    timer.bindRepository(timerRepo);
  });

  test('a session is free while it goes on and titled so', () {
    expect(isFreeStudyTask(_free()), isTrue);
    expect(isFreeStudyTask(_free(status: 'running')), isTrue);
    expect(isFreeStudyTask(_free(status: 'done')), isFalse);
    expect(isFreeStudyTask({..._free(), 'title': 'حل تست'}), isFalse);
    expect(freeStudyPlannedMinutes(61), 2);
    expect(freeStudyPlannedMinutes(10), 1);
  });

  test('creates a timed task for now, one block long', () async {
    final at = DateTime(2026, 12, 6, 17, 40);
    final task = await FreeStudyApi(repo).create(now: at);
    final input = repo.inputs('createTask').single;
    expect(input['title'], kFreeStudyTitle);
    expect(input['type'], 'TIMED');
    expect(input['durationM'], kFreeStudyBlockMinutes);
    expect(input['date'], startsWith('2026-12-06T17:40'));
    expect(task['id'], 'free-1');
    expect(task['durationSeconds'], kFreeStudyBlockMinutes * 60);
  });

  test('a running session grows by a block before it runs out', () async {
    final extender = FreeStudyExtender(timer: timer, api: () => FreeStudyApi(repo))..attach();
    addTearDown(extender.detach);
    // Five minutes left of the first block.
    timer.load(taskId: 'free-1', totalSeconds: 120 * 60, elapsedSeconds: 115 * 60, taskData: _free(elapsed: 115 * 60));
    await timer.start();
    await Future<void>.delayed(Duration.zero);
    expect(repo.inputs('updateTask').single, {'durationM': 240});
    expect(timer.totalSeconds, 240 * 60);
    expect(timer.isRunning, isTrue);
  });

  test('a planned task never grows', () async {
    final extender = FreeStudyExtender(timer: timer, api: () => FreeStudyApi(repo))..attach();
    addTearDown(extender.detach);
    timer.load(taskId: 't1', totalSeconds: 45 * 60, elapsedSeconds: 44 * 60, taskData: {..._free(), 'id': 't1', 'title': 'حل تست'});
    await timer.start();
    await Future<void>.delayed(Duration.zero);
    expect(repo.inputs('updateTask'), isEmpty);
  });

  Future<void> pumpPrompt(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(RepositoryProvider<GraphQLRepository>.value(
      value: repo,
      child: MaterialApp(
        navigatorKey: key,
        builder: (context, child) => Stack(children: [child!, TaskReportPrompt(navigatorKey: key)]),
        home: const Scaffold(body: SizedBox()),
      ),
    ));
  }

  testWidgets('a finished session is cut to its minutes, then named', (tester) async {
    await pumpPrompt(tester);
    final task = _free(elapsed: 25 * 60 + 10);
    timer.load(taskId: 'free-1', totalSeconds: 120 * 60, elapsedSeconds: 25 * 60 + 10, taskData: task);
    await tester.runAsync(() => timer.complete());
    await tester.pumpAndSettle();

    expect(repo.inputs('updateTask').first, {'durationM': 26});
    expect(find.text('۲۶ دقیقه درس خوندی.'), findsNothing);
    expect(find.text('۲۵ دقیقه درس خوندی.'), findsOneWidget);
    expect(find.byKey(const ValueKey('free-study-details')), findsOneWidget);

    // Nothing typed: it asks for a title or «بعداً».
    await tester.tap(find.byKey(const ValueKey('free-study-save')));
    await tester.pumpAndSettle();
    expect(repo.inputs('updateTask').length, 1);

    await tester.enterText(find.byKey(const ValueKey('free-study-title')), 'حل تست حرکت‌شناسی');
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey('free-study-save')));
    await tester.pumpAndSettle();
    expect(repo.inputs('updateTask').last, {'title': 'حل تست حرکت‌شناسی', 'tagNames': <String>[]});
    expect(task['title'], 'حل تست حرکت‌شناسی');

    // Then the report, with the title under the time.
    expect(find.byKey(const ValueKey('task-report-step')), findsOneWidget);
    expect(find.text('حل تست حرکت‌شناسی'), findsOneWidget);
    expect(find.text('به تمرکزت تو این مطالعه چه امتیازی می‌دی؟'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('task-report-skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('task-report-popup')), findsNothing);
  });

  testWidgets('«بعداً» keeps «مطالعه آزاد» and goes on to the report', (tester) async {
    await pumpPrompt(tester);
    timer.load(taskId: 'free-1', totalSeconds: 120 * 60, elapsedSeconds: 600, taskData: _free(elapsed: 600));
    await tester.runAsync(() => timer.complete());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('free-study-later')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('task-report-step')), findsOneWidget);
    expect(repo.inputs('updateTask').map((i) => i.keys.toSet()), [
      {'durationM'},
    ]);
  });

  testWidgets('under a minute is not kept', (tester) async {
    await pumpPrompt(tester);
    timer.load(taskId: 'free-1', totalSeconds: 120 * 60, elapsedSeconds: 20, taskData: _free(elapsed: 20));
    await tester.runAsync(() => timer.complete());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.requests.where((r) => r.query.contains('deleteTask')).single.variables, {'id': 'free-1'});
    expect(find.byKey(const ValueKey('task-report-popup')), findsNothing);
    expect(find.text('کمتر از یک دقیقه بود؛ ثبت نشد.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a planned task gets the plain report', (tester) async {
    await pumpPrompt(tester);
    timer.load(taskId: 't1', totalSeconds: 45 * 60, elapsedSeconds: 45 * 60, taskData: {..._free(), 'id': 't1', 'title': 'حل تست'});
    await tester.runAsync(() => timer.complete());
    await tester.pumpAndSettle();
    expect(find.text('تسک تموم شد.'), findsOneWidget);
    expect(find.byKey(const ValueKey('free-study-details')), findsNothing);
    expect(repo.inputs('updateTask'), isEmpty);
  });

  group('home card', () {
    Future<List<(Map<String, dynamic>, bool)>> pumpCard(WidgetTester tester, {List<DashboardTaskItem>? today}) async {
      final opened = <(Map<String, dynamic>, bool)>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: FreeStudyCard(
              todayTasks: today,
              api: FreeStudyApi(repo),
              timer: timer,
              openDesk: (context, task, {required autostart}) async => opened.add((task, autostart)),
            ),
          ),
        ),
      ));
      return opened;
    }

    testWidgets('one tap makes a session and opens the desk running', (tester) async {
      final opened = await pumpCard(tester);
      expect(find.text('شروع مطالعه'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('free-study-start')));
      await tester.pumpAndSettle();
      expect(repo.inputs('createTask'), hasLength(1));
      expect(opened.single.$1['id'], 'free-1');
      expect(opened.single.$2, isTrue);
    });

    testWidgets('a paused session today is picked up, not doubled', (tester) async {
      final opened = await pumpCard(tester, today: const [
        DashboardTaskItem(id: 'old', title: kFreeStudyTitle, percentage: 10, doneDuration: 12, maxDuration: 120, durationText: '', elapsedSeconds: 720, isDone: false),
      ]);
      await tester.tap(find.byKey(const ValueKey('free-study-start')));
      await tester.pumpAndSettle();
      expect(repo.inputs('createTask'), isEmpty);
      expect(opened.single.$1['id'], 'old');
    });

    testWidgets('while a timer runs it leads back to the desk', (tester) async {
      final task = {..._free(), 'id': 't1', 'title': 'حل تست'};
      timer.load(taskId: 't1', totalSeconds: 45 * 60, elapsedSeconds: 0, taskData: task);
      await tester.runAsync(() => timer.start());
      final opened = await pumpCard(tester);
      expect(find.text('برگرد سر میز'), findsOneWidget);
      expect(find.byKey(const ValueKey('free-study-clock')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('free-study-start')));
      await tester.pump();
      expect(repo.inputs('createTask'), isEmpty);
      expect(opened.single.$1, same(task));
      expect(opened.single.$2, isFalse);
      timer.clear();
      await tester.pump(const Duration(seconds: 2));
    });
  });

  test('studiedLabel', () {
    expect(studiedLabel(const Duration(seconds: 20)), '۱ دقیقه');
    expect(studiedLabel(const Duration(minutes: 47)), '۴۷ دقیقه');
    expect(studiedLabel(const Duration(minutes: 60)), '۱ ساعت');
    expect(studiedLabel(const Duration(minutes: 80)), '۱ ساعت و ۲۰ دقیقه');
  });
}
